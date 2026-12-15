# Task board

Every piece of work in this repo is a GitHub issue. Agent sessions open and
label them; a workflow mirrors the labels onto a GitHub Project so the board
stays current without anyone touching it.

## Columns

| Column      | Meaning                                    | Set by                                        |
| ----------- | ------------------------------------------ | --------------------------------------------- |
| Todo        | Open issue with no status label            | Anyone opening an issue                       |
| In Progress | `status: in progress`                      | Agent at start of work, or any push to `claude/**` |
| In Review   | `status: in review`                        | Opening a pull request                        |
| Blocked     | `status: blocked`                          | Agent when it needs something from you        |
| Done        | Issue closed                               | Merging the pull request                      |

Issues the workflow opens on its own carry the `agent` label and a
`Branch: \`claude/...\`` line in the body, which is how later pushes and the
pull request find the same issue.

## What the workflow does (`.github/workflows/board.yml`)

- **Push to a `claude/**` branch:** finds the issue referenced in the commit
  messages (`Refs #12`) or by branch; creates one from the head commit subject
  if there is none; labels it in progress.
- **Pull request opened:** finds the issue from the PR title or body or branch;
  labels it in review.
- **Pull request merged:** closes the issue. Closed without merging puts it
  back to in progress.
- **Issue labeled or unlabeled:** mirrors the status label to the Project's
  Status column, so a label changed by hand also moves the card.

Without a Project configured, everything above still works at the label level
and the Issues page filtered by label is the board.

## One-time setup (about five minutes, GitHub UI)

1. **Create the Project.** On your GitHub profile, Projects, New project,
   choose the Board template. Name it, for example, "AI Macro Tracker".
2. **Add the missing columns.** The template ships with Todo, In Progress and
   Done. Open the Status field settings and add options named exactly
   `In Review` and `Blocked`.
3. **Link it to the repo.** Project menu, Settings, Manage access is not
   needed for a single user; instead open the repo, Projects tab, Link a
   project, pick it. Then in the Project's Workflows turn on
   *Auto-add to project* for this repo (filter `is:issue`), and leave
   *Item closed → Done* and *Pull request merged → Done* on.
4. **Create a token so the workflow can move cards.** Settings, Developer
   settings, Personal access tokens, Fine-grained. Resource owner: you.
   Repository access: this repo. Account permissions: Projects, Read and
   write. (A classic token with `repo` and `project` scopes also works.)
5. **Give the repo the token and the project number.** In the repo, Settings,
   Secrets and variables, Actions:
   - Secret `PROJECT_TOKEN`: the token from step 4.
   - Variable `PROJECT_NUMBER`: the number at the end of the project URL
     (`github.com/users/<you>/projects/<number>`).
   - Variable `PROJECT_OWNER` is only needed if the project lives under an
     organization rather than your user.

The board URL is the project URL from step 5. It refreshes live while open.
