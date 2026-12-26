# about: set About and topics

Read README.en.md (or README.md if absent), and generate and apply the GitHub About (description) and topics.

## Procedure

1. **Check the README**
   - If there is `README.en.md`, read it preferentially; otherwise read `README.md`.

2. **Generate content**
   - **Description**: generate an English sentence (about 100–120 characters) saying in one sentence what the repo does.
   - **Topics**: extract 5–10 keywords from the tech stack, use, and main features.

3. **Confirm and apply**
   - Present the proposed description and topics to the user and get confirmation.
   - After confirmation, first delete all existing topics (clean reset), then apply the settings with `gh repo edit`.
     - For deletion, get existing topics with `gh repo view --json repositoryTopics` and remove each with `--remove-topic`.
