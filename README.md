# Quest Adventures

A small WoW: Forever addon for viewing quest chains in the default quest log.

## Installation

Copy the `QuestAdventures` folder into `World of Warcraft/_forever_/Interface/AddOns`
(or the `Interface/AddOns` folder for your Forever installation), then enable it
on the character selection screen. Reload the UI after installing.

Open a quest in the quest log and click the chain icon beside **Back**. Click it
again to close the chain. Scroll over the chain to see longer lists. Completed
quests are green and the selected quest is marked **Current**.

Quest Adventures loads without dependencies. Full chain relationships require
the Forever version of [QuestieDB](https://github.com/Questie/QuestieDB), enabled
as a separate addon (Questie may already provide it). Without it, the chain
panel explains that the database is unavailable. Relationships come from
QuestieDB and may include parallel or alternative prerequisites; missing data
and very large chains may make a list incomplete. Completion is based on the
client's character quest-completion flags.
