# Goal widget

A calm desktop reminder for one goal: its name, a live countdown to the deadline,
and a ring that shows how much of the time between start and deadline has burned.
Hold the ring for about a second to mark the goal done.

One widget per goal: add several widgets for several goals.

## Settings (widget editor)

| Field     | Format                                         | Notes                                        |
|-----------|------------------------------------------------|----------------------------------------------|
| Goal      | any text                                       |                                              |
| Deadline  | `2027-03-01`, `2027-03-01 18:00`, `01.03.2027` | a date without a time means the end of day   |
| Started   | same formats                                   | leave empty: the widget saves the moment it first appears |
| Completed | toggle                                         | turn off to reopen a finished goal           |

## Install into the running shell

The serpantinum installer keeps each version in
`~/.local/share/serpantinum/versions/<version>/` and replaces it on update,
so the widget is kept as a patch and applied on top:

```bash
extras/goal-widget/apply.sh           # install, then reloads the shell
extras/goal-widget/apply.sh --revert  # remove
```

Run `apply.sh` again after every serpantinum update. If upstream changed the
same lines, the script stops without touching anything and the patch needs updating.

## Regenerate the patch after editing the widget

The branch is based on `7c1f7718`, the commit the installed 2.7.3 build was made from
(the name of its folder in `versions/`). After committing your changes, from the repository root:

```bash
git diff 7c1f7718 -- src > extras/goal-widget/goal-widget.patch
```

After a serpantinum update, rebase the branch onto the new version's commit first.
