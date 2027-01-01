# Quest Adventures

A small WoW: Forever addon for viewing quest chains in the default quest log.

## Installation

Install and enable the Forever version of
[QuestieDB](https://github.com/Questie/QuestieDB). Copy the `QuestAdventures`
folder into `World of Warcraft/_forever_/Interface/AddOns` (or the
`Interface/AddOns` folder for your Forever installation), then enable both
addons on the character selection screen. Restart the client after installing.

Open a quest in the quest log and click the chain icon beside **Back**. Click it
again to close the chain. Scroll over the chain to see longer lists. Completed
quests are green and the selected quest is marked **Current**.

Quest Adventures requires the separate QuestieDB addon and will not load if it
is missing or disabled. Relationships come from QuestieDB and may include
parallel or alternative prerequisites; missing data and very large chains may
make a list incomplete. Completion is based on the client's character
quest-completion flags.
