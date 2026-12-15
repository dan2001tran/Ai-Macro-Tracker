// Keeps the task board in sync with agent work.
//
// Source of truth: one GitHub issue per task, with a `status: *` label.
//   push to claude/**        -> find or create the issue, label "in progress"
//   pull_request opened      -> label "in review"
//   pull_request merged      -> close the issue
//   issues labeled/unlabeled -> mirror the label into the Project's Status column
//
// Issue operations use GITHUB_TOKEN. Moving Project cards needs a token with
// project scope (PROJECT_TOKEN) and the project number (PROJECT_NUMBER); when
// either is missing the Project step is skipped and labels still work.

import { readFileSync } from "node:fs";

const token = process.env.GH_TOKEN;
const projectToken = process.env.PROJECT_TOKEN || "";
const projectNumber = Number(process.env.PROJECT_NUMBER || 0);
const [owner, repo] = process.env.GITHUB_REPOSITORY.split("/");
const projectOwner = process.env.PROJECT_OWNER || owner;
const eventName = process.env.GITHUB_EVENT_NAME;
const event = JSON.parse(readFileSync(process.env.GITHUB_EVENT_PATH, "utf8"));

const STATUS = {
  "status: in progress": "In Progress",
  "status: in review": "In Review",
  "status: blocked": "Blocked",
};
const STATUS_LABELS = Object.keys(STATUS);

async function rest(method, path, body, tok = token) {
  const res = await fetch(`https://api.github.com${path}`, {
    method,
    headers: {
      authorization: `Bearer ${tok}`,
      accept: "application/vnd.github+json",
      "content-type": "application/json",
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  if (!res.ok) throw new Error(`${method} ${path} -> ${res.status} ${await res.text()}`);
  return res.status === 204 ? null : res.json();
}

async function graphql(query, variables) {
  const res = await fetch("https://api.github.com/graphql", {
    method: "POST",
    headers: { authorization: `Bearer ${projectToken}`, "content-type": "application/json" },
    body: JSON.stringify({ query, variables }),
  });
  const json = await res.json();
  if (json.errors) throw new Error(JSON.stringify(json.errors));
  return json.data;
}

const issuesPath = `/repos/${owner}/${repo}/issues`;
const branchLine = (branch) => `Branch: \`${branch}\``;

// --- Finding the issue for a piece of work -------------------------------

async function issueByNumber(n) {
  try {
    const issue = await rest("GET", `${issuesPath}/${n}`);
    return issue.pull_request ? null : issue;
  } catch {
    return null;
  }
}

async function issueFromText(text) {
  for (const [, n] of text.matchAll(/#(\d+)/g)) {
    const issue = await issueByNumber(n);
    if (issue) return issue;
  }
  return null;
}

async function issueForBranch(branch) {
  const open = await rest("GET", `${issuesPath}?labels=agent&state=open&per_page=100`);
  return open.find((i) => !i.pull_request && (i.body || "").includes(branchLine(branch))) || null;
}

async function createIssue(title, branch, extra = "") {
  const body = [
    `Opened automatically from agent work on this branch.`,
    ``,
    branchLine(branch),
    extra,
  ].join("\n");
  const issue = await rest("POST", issuesPath, { title, body, labels: ["agent"] });
  console.log(`created issue #${issue.number}: ${title}`);
  return issue;
}

// --- Labels ---------------------------------------------------------------

async function setStatus(issue, label) {
  const current = issue.labels.map((l) => l.name);
  for (const old of STATUS_LABELS) {
    if (old !== label && current.includes(old)) {
      await rest("DELETE", `${issuesPath}/${issue.number}/labels/${encodeURIComponent(old)}`);
    }
  }
  if (label && !current.includes(label)) {
    await rest("POST", `${issuesPath}/${issue.number}/labels`, { labels: [label] });
  }
  console.log(`#${issue.number} -> ${label || "(no status)"}`);
  return issueByNumber(issue.number);
}

// --- Project board --------------------------------------------------------

function statusName(issue) {
  if (issue.state === "closed") return "Done";
  const label = issue.labels.map((l) => l.name).find((n) => STATUS[n]);
  return label ? STATUS[label] : "Todo";
}

async function syncProject(issue) {
  if (!projectToken || !projectNumber) {
    console.log("project sync skipped: PROJECT_TOKEN or PROJECT_NUMBER not set");
    return;
  }
  const fields = `projectV2(number: $number) {
    id
    field(name: "Status") { ... on ProjectV2SingleSelectField { id options { id name } } }
  }`;
  let data;
  try {
    data = (await graphql(`query($login: String!, $number: Int!) { user(login: $login) { ${fields} } }`,
      { login: projectOwner, number: projectNumber })).user;
  } catch {
    data = (await graphql(`query($login: String!, $number: Int!) { organization(login: $login) { ${fields} } }`,
      { login: projectOwner, number: projectNumber })).organization;
  }
  const project = data.projectV2;

  const node = await graphql(
    `query($id: ID!) { node(id: $id) { ... on Issue { projectItems(first: 50) { nodes { id project { id } } } } } }`,
    { id: issue.node_id },
  );
  let item = node.node.projectItems.nodes.find((n) => n.project.id === project.id);
  if (!item) {
    const added = await graphql(
      `mutation($project: ID!, $content: ID!) { addProjectV2ItemById(input: {projectId: $project, contentId: $content}) { item { id } } }`,
      { project: project.id, content: issue.node_id },
    );
    item = added.addProjectV2ItemById.item;
    console.log(`#${issue.number} added to project`);
  }

  const wanted = statusName(issue);
  const option = project.field.options.find((o) => o.name.toLowerCase() === wanted.toLowerCase());
  if (!option) {
    console.log(`project has no Status option named "${wanted}"; add it in the project settings`);
    return;
  }
  await graphql(
    `mutation($project: ID!, $item: ID!, $field: ID!, $option: String!) {
      updateProjectV2ItemFieldValue(input: {projectId: $project, itemId: $item, fieldId: $field, value: {singleSelectOptionId: $option}}) { projectV2Item { id } }
    }`,
    { project: project.id, item: item.id, field: project.field.id, option: option.id },
  );
  console.log(`#${issue.number} project status -> ${wanted}`);
}

// --- Event handlers -------------------------------------------------------

async function onPush() {
  const branch = event.ref.replace("refs/heads/", "");
  if (event.deleted) return;
  if (branch === event.repository?.default_branch) {
    console.log("push to the default branch; nothing to track");
    return;
  }
  const commits = event.commits || [];
  const messages = commits.map((c) => c.message).join("\n");
  let issue = (await issueFromText(messages)) || (await issueForBranch(branch));
  if (!issue) {
    const subject = (event.head_commit?.message || `Work on ${branch}`).split("\n")[0];
    issue = await createIssue(subject, branch);
  }
  if (issue.state === "open" && !issue.labels.some((l) => l.name === "status: in review")) {
    issue = await setStatus(issue, "status: in progress");
  }
  await syncProject(issue);
}

async function onPullRequest() {
  const pr = event.pull_request;
  const branch = pr.head.ref;
  let issue =
    (await issueFromText(`${pr.title}\n${pr.body || ""}`)) || (await issueForBranch(branch));
  if (!issue && event.action !== "closed") {
    issue = await createIssue(pr.title, branch, `Pull request: #${pr.number}`);
  }
  if (!issue) return;

  if (event.action === "closed") {
    if (pr.merged) {
      await rest("PATCH", `${issuesPath}/${issue.number}`, { state: "closed", state_reason: "completed" });
      issue = await setStatus(await issueByNumber(issue.number), null);
    } else {
      issue = await setStatus(issue, "status: in progress");
    }
  } else if (!pr.draft) {
    issue = await setStatus(issue, "status: in review");
  }
  await syncProject(issue);
}

async function onIssue() {
  if (event.issue.pull_request) return;
  await syncProject(await issueByNumber(event.issue.number));
}

const handlers = { push: onPush, pull_request: onPullRequest, issues: onIssue };
const handler = handlers[eventName];
if (!handler) {
  console.log(`no handler for ${eventName}`);
} else {
  await handler();
}
