---
name: pr-workflow
description: The standard flow (Issue 実装から PR まで) from implementation based on an Issue file, through the verifier's judgment and the user's confirmation only when needed (usability, departures from the agreement, real hardware), to opening a PR. The user performs the merge
disable-model-invocation: true
---
Execute the issue with the following steps. Pass the path of the issue file in $ARGUMENTS.
**Premise: the AI implements and commits, receives the verifier's (確認者, `issue-verifier`) judgment, stops only when there is something for the user to look at, and fixes findings in this session. The verifier confirms correctness of behavior; what the user looks at is usability, departures from what was agreed at filing, and checks the agent cannot run (rebuild, deploy, real hardware). When there is nothing to look at or the user gives OK, you are responsible through closing the Issue and opening a PR. The user presses merge via `i` or on GitHub. The only thing done to the remote is pushing your own branch; do not push to main.**

**Whenever there is waiting or rework, note it in one line on the spot in a memo outside the worktree.** Run commands with `time`, and for the verifier, note the time you launched it and the time the result came back. Recalling afterwards loses counts and times. How to put it in the PR body is in step 11-3 and in 「待ちと手戻りの書き方」 at the end.

1. Read the issue file. If an id listed in the frontmatter `depends:` is not in the worktree's `issues/done/`, the prerequisite Issue has not been merged yet, so report and stop (normally this does not happen because `i` rejects it first)
2. With `git status`, confirm the branch is `claude/{id}-{branch-slug}` and the working tree is clean (the branch and worktree have already been created by `i`). If not, report and stop
3. Read the target files and implement
   - If you notice work that departs from the Issue's 「対象」 and 「内容」, ask with AskUserQuestion before touching it: 「新しい Issue にする / この Issue の中で直す / 見送る」. Do not fix silently, and do not drop silently
   - If it is 「新しい Issue にする」, write an Issue with `status: draft` in the format of the local-issue skill (template, how to assign `id`) and return to the main line. It goes not in the worktree but in **`issues/` of the original repo (main checkout)**, and you neither stage nor commit it. The Issue file on the main side stays untracked on the premise that `i` picks it up; putting it in the worktree breaks the target match of step 6 and it disappears when the worktree is deleted. Decide `id` right before writing by looking at the original repo's `issues/` (including `done/`), so that the number does not collide with a draft the advisor (相談者) wrote in the same `issues/`
   - Do not change `status:` of other Issue files. Close this Issue in step 11
   - **For changes that appear on screen, show the screen first.** Skip this bullet for Issues without a screen. This is because if the shape changes over usability, tests and ledger written beforehand are wasted
     1. Build the screen to a working form. Do not write tests or ledger yet. Do not commit either
     2. Start the development server and have `screen-operator` operate it, passing the top URL and the screen route written in the Issue's 確認. Compare the returned 「見えたもの」 with the Issue, fix if different, and run again. Look at the screenshots yourself and fix layout breakage too
        - Do not put operations a headless browser cannot reproduce (whole-screen sharing, OS permission or sharing dialogs, printing, notifications) in the route. Rewrite it into a route that replaces the browser API and confirms the arguments passed and the handling of failure. Ask the user for the real operation in 3
        - Put the data for the state to be shown in here, before the route. Do not make the user create it by URL or command
     3. Open the screen with `crit-live <url>`, hand it over, ask them to **look at usability**, and stop. Show only the screen that changed and what changed; do not ask them to check behavior or values. That was confirmed in 2. If there are real operations removed from the route in 2, add that you would like them to try just those
        - `<url>` must be one that a not-logged-in browser can open and get in without stopping at the production login (Google, etc.). If the verification methods in the repo's CLAUDE.md include a temporary login, pass a URL that starts from that temporary login
     4. When a fix request comes back, fix it and return to 3. For appearance fixes (arrangement, wording, width, color, spacing), do not rerun 2. If you changed even the values shown, rows, or presence of buttons, rerun 2. Once OK, write the tests and ledger and go to step 4
4. Do the pre-submission checks following the issue's 「確認」 items and the 「静的チェック / 検証手段」 of the repo CLAUDE.md. Also read code and check caller and import consistency. Do not run execution or deploy commands (rebuild / deploy / production startup)
5. If the issue's guarantee section affects the entries of the repo's guarantee ledger `docs/guarantees/` (new guarantee, change, retirement), add or fix, within the same PR as the tests, a one-line guarantee and its test in the table of the relevant ledger file. Do not start a file or section per Issue. A missed ledger update is treated as unfinished implementation
6. For documents going outside or when proofreading is requested, have `jp-proofreader` proofread, following 「Agree on the outline before writing Markdown documents」 in the common guide. Then `git add {changed files}`, run `bash .claude/skills/pr-workflow/scripts/check-scope.sh {path of issue file}`, and confirm exit code 0 (a script comparing whether the staged changes match the issue's 「対象」; if the guarantee ledger was updated, it must also be included in the targets). If nonzero, the missing and extra paths are printed, so go back to implementation
7. Commit (include the guarantee ledger in the same commit if updated). Put the report in the message body, written in Japanese (it becomes the basis of the PR body in step 11). Do not create temporary files; pass it on standard input with a heredoc so it fits in one command:
   ```
   git commit -F - <<'EOF'
   {type}: {title}

   ## 変更内容
   {expand the issue's 内容 field}

   ## 保証
   {for each item of the issue's guarantee section → the test (file and test name) that pins it. If there is no test, `なし（理由）` as in the Issue}

   ## 静的確認結果
   {results for the 確認 items. Include the check-scope.sh result (exit code 0)}

   ## 検証手順
   {checks not completed on the Agent side (run, deploy, visual), written following the verification-step template in the repo CLAUDE.md. Omit if none}
   EOF
   ```
8. Have the verifier (`issue-verifier`) check. Pass only the path of the Issue file and the path of the worktree; do not write what was built how or where to look. For an Issue that appears on screen, also pass the top URL of the running screen. If there is a 「否」, return to step 3 and fix it, redo steps 4–7, and receive the verifier's judgment again. When there is no 「否」, go to step 9
9. Line up the items requiring approval, and if there are any, stop without pushing or creating a PR. The items are the following three; write 「なし」 for one that does not apply
   1. **The verifier's judgment.** Show the judgment table from step 8 as is. If there is a 「判定できない」, add what is missing
   2. **Departures from what was agreed at filing.** Additions or changes of guarantees not in the guarantee section, reinterpretation of 確認 items, spread to files not in `対象`, and out-of-scope items and points falling short of the purpose raised by the verifier. Attach the grounds and ask whether to adopt them (for points falling short of the purpose, whether to add them)
   3. **What a person looks at.** Of the Issue's `人が見るもの`, the checks the agent cannot run (rebuild, deploy, real hardware). If you changed the screen after receiving the usability OK in step 3, the changed screen and what you changed. The user does rebuild, deploy, and production startup

   **If all three are 「なし」 and every verifier judgment is 「合」, proceed to step 11 without stopping.** Do not ask the user to cross-check behavior. The verifier has confirmed it. When stopping, output the following:
   ✅ Committed on {branch}: {type}: {title}
   Files: {`git diff --name-only main...HEAD`. Do not paste the diff}
   Verifier: {item 1}
   Scope: {item 2}
   Verify: {item 3}

   Show it with crit only when asked to see the diff. In the worktree run `crit stop` (without `--all`) to stop the review of this branch opened before, then start `crit --base-branch main` with `run_in_background: true`, put the URL (`http://localhost:<port>`), and add 「ブラウザでレビューし、終わったら Finish Review を押してください」. It blocks until the user presses Finish Review; **do not read the review file first or make the user type anything**. When it completes, follow the instructions on stdout and fix findings in step 10. A Finish Review with no findings is a signal that they have finished looking at the diff, not an explicit instruction to open a PR
10. If asked for fixes, fix with additional commits if within the Issue's scope (handling of out-of-scope is as in step 3). Handle screen fixes the same as 4 of "show the screen first" in step 3. Redo the checks of step 4 for the fixed range, receive the verifier's judgment of step 8 again, and return to step 9. Do not file a new Issue for fixes
    When fixing after the verifier's judgment (fixing a 「否」, fixing the user's findings), do not start a new verifier; resume the same verifier with `SendMessage`. Pass only the range of commits added after the previous judgment (`<HEAD of previous judgment>..HEAD`); do not write what was fixed. If it cannot be resumed because the session changed, or the fix touched half or more of the Issue's targets, check from the start with a new verifier
11. When you did not stop at step 9, or after stopping the user explicitly says to open a PR, proceed in the following order. If stopped and there is no explicit instruction, do not proceed
    1. `git mv` the Issue file to `done/` in the same level, and change the frontmatter `status: open` to `status: close`. Commit with `chore(issues): close {id}`
    2. `git push -u origin {branch}`
    3. Open a PR (base is main, the title is that of the implementation commit of step 7). Use that commit's body as the basis of the body and rewrite it, in Japanese, to the final state reflecting the fixes of step 10. Include the verifier's last judgment table as `## 確認者の判定`, and below it put the noted waiting and rework as `## 待ちと手戻り` (how to write them is in 「待ちと手戻りの書き方」)
    4. Add the following record at the top of the file in `done/`, commit with `chore(issues): record PR for {id}`, and push
       ```
       ## PR記録: {PR title}
       issue: {id} ({file name})
       PR: {PR URL}

       {PR body}

       ---

       ```
    5. Output the following and end. The user presses merge via `i` or on GitHub. Squash-merge only when the user asks
       ✅ PR: {PR URL}
       Next: このセッションを閉じる → `i` でマージ（worktree は閉じたときに、ブランチはマージで消える）

## 待ちと手戻りの書き方

Keep what cost time during one Issue. Time is lost in two forms: rework, redoing what was already done once, and waiting, a step that takes long in one go.
Most of both happen because something is missing somewhere in procedure, tools, guards, or how the Issue was cut. Keeping it in the PR body lets you notice when the same gap occurs in another PR.
To tell apart a PR without the section from a PR where nothing happened, write `なし` if there was nothing.

What to write (rework):

- A 「否」 from the verifier, and the redo that fixed it
- Something fixed because a check or CI failed
- Stopping because the Issue body was insufficient, or asking the user again
- A hook or deny stopped even a correct operation and you took a detour. Do not write ones where stopping was right
- Fixing by hand a spread not written in the Issue

What to write (waiting): a step taking over 10 minutes in one go (tests, build, the verifier's judgment, etc.). Write it even if it was not redone.

What not to write: the user's usability fixes (planned redo, deciding after seeing something working), taking in main, typos fixed on the spot in under a minute.

Measure time rather than writing estimates. One cause is one row of the table; redos that continued from the same cause are combined into one row, with the count written in 「失ったもの」. Waiting is one row per step.

The table is written in Japanese.

```markdown
## 待ちと手戻り

| 種類 | 何が起きたか | 失ったもの | 原因の分類 | 仕組みで防げたか |
|---|---|---|---|---|
| <手戻り／待ち> | <見えた事実と、分かった原因> | <回数>。<測った時間> | <分類> | 防げた：<どのファイルのどこに何があれば> / 防げない |
```

| Category (分類) | What falls under it |
|---|---|
| 手順の欠け | A procedure not written in a skill or CLAUDE.md, or written but wrong |
| 道具の欠け | Checks or rewrites repeated by hand that could have been a script |
| ガードの摩擦 | A hook or deny stopped even a correct operation. The reason for stopping or the way to write it so it passes was not clear |
| Issue の切り方 | The Issue body was insufficient, wrong, or too broad in scope |
| 実装者の不注意 | Both procedure and tools were in place but something was overlooked |

Do not make a row written as 防げた 「実装者の不注意」. Depending on what was missing, make it one of the other four.
