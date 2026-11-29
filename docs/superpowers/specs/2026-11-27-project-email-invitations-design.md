# Project email invitations

Creators invite someone to a non-personal project by email. The address stays off the project until that person opens the link and presses Accept. The invitation form uses the same card as a settings form: title, close, stacked fields, and a full-width accent submit.

## Decisions

- Submitting the form always creates a pending invitation and sends one email. It never creates a user or a membership.
- The form is its own page. Invite sits beside Edit project on the project page. Personal projects show Edit project alone.
- The form collects one email and a role: viewer, follower, or contributor. Follower is the default.
- The email link opens an Accept card. Joining happens only when they press Accept.
- A `ProjectInvitation` record holds the pending invite. A membership means someone has joined.
- The invitation page lists pending invites and can revoke one.
- The project page keeps role changes and Remove for people who have joined. The instant Add member form is removed.
- Invitations do not expire. Revoke is how a creator cancels one.
- Only the project creator can invite. Personal projects cannot be invited to.

## Model

`ProjectInvitation` belongs to a project and to an inviter (`User`).

| Column | Notes |
| --- | --- |
| `project_id` | Required |
| `inviter_id` | The creator who sent it |
| `email_address` | Stripped and downcased, same as `User` |
| `role` | `viewer` 0, `follower` 1, `contributor` 2. Check constraint limits the column to those three. |
| `token` | Unique, generated with `SecureRandom.urlsafe_base64(32)` before validation |
| `accepted_at` | Null while pending |

Pending means `accepted_at` is null. One pending invitation per project and email, enforced by a unique index on `(project_id, email_address)` where `accepted_at` is null.

The model rejects, on create:

- a blank or malformed email, or an email longer than 254 characters
- a personal project
- an email that already belongs to a member of that project, including the creator, with "is already a member of this project"
- a second pending invitation for the same project and email, with "already has a pending invitation"

Someone who left the project has no membership, so they can be invited again. An older accepted row does not block that.

`accept!(user)` runs in one transaction. It finds or builds that user's membership, sets the invited role when the membership is not the creator, and stamps `accepted_at`. The controller calls it only when the signed-in email matches and the invitation is still pending.

Revoke destroys the row. Accepted rows stay so the link can explain that this person already joined.

## Routes

- `GET /projects/:project_id/invitations/new`
- `POST /projects/:project_id/invitations`
- `DELETE /projects/:project_id/invitations/:id`
- `GET /invitations/:token`
- `POST /invitations/:token/acceptance`

`POST /projects/:project_id/memberships` is removed. Membership update and delete stay.

A role outside viewer, follower, and contributor is a 400. An unknown or revoked token is a 404. An unauthenticated visit to the accept link uses the existing sign-in stash, then onboarding for a new account, then returns to the link. Confirming a code is still the only step that creates an account and its personal project.

## Email

`InvitationMailer` sends with `deliver_later`. The subject is `Invitation to {project name}`. In development, delivery prints the accept URL to the server terminal.

## Accept page

The accept page is outside the project controllers.

- Pending, and the signed-in email matches: project name, role, and Accept invitation.
- Pending, and the signed-in email does not match: "This invitation was sent to {email}." The session stays.
- Accepted, and the signed-in user is that member: they already joined, with a link to the project.
- Accepted for someone else, or revoked: 404.

Accept redirects to the project with "You joined {project name}." A second accept does not add a membership. If they already joined another way, accept keeps the single membership and sets the invited role.

## Tests

`web/test/integration/project_invitation_workflows_test.rb` covers invite, duplicate and invalid addresses, authorization, sign-in and onboarding for a new address, accept, mismatch, revoke, and upgrading a follower who already joined a public project.
