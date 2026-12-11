# SPDX-License-Identifier: MIT  (Copyright (c) 2026 phrontisteries; see LICENSE)
# Brokerastered: the Broker role trades and bargains better, negotiates cheaper, mines faster and more,
# and prefers trading, crafting, mining and art work.
#  - Effectors.json: source recipe recipes\Brokerastered\Effectors.json (#APPEND onto the role's effects)
#  - Role.json: built here from the CURRENT game's Broker role levels, writing only goalPreferences,
#    so the role's requirements (treasury, skills, furniture) and its assign effects keep their game values.

$script:Broker = [ordered]@{
    RoleId = "broker"
    # Work preferences removed at every role level (any value)
    RemovePreferences = @("PhysicalLabourPreference", "AnimalPreference", "MeleeCombatPreference", "RangedCombatPreference")
    # Work preferences added at every role level
    AddPreferences    = [ordered]@{ TradingPreference = 5; CraftingPreference = 5; MiningPreference = 5; ArtPreference = 5 }
}

function Build-Brokerastered_Role {
    param( [Parameter(Mandatory)]$RawJson )
    $role = $RawJson.repository | Where-Object { $_.id -eq $Broker.RoleId }
    if (-not $role) { throw "Role '$($Broker.RoleId)' not found in Role.json" }
    # Role levels and preferences have no id: the game matches them by their first field ("level", "key"), and a
    # list item that is left out is KEPT, not removed. So each level lists the exact vanilla preferences to drop
    # under #REMOVE (whole-item match), then the added preferences, which merge by key (added, or value updated).
    $levels = foreach ($level in @($role.roleLevels)) {
        $first = @($level.PSObject.Properties)[0].Name
        if ($first -ne 'level') { throw "Broker role levels now start with '$first', not 'level': review the matching before rebuilding." }
        $drop = @($level.goalPreferences | Where-Object { $Broker.RemovePreferences -contains $_.key })
        $out = [ordered]@{ level = $level.level }
        if ($drop.Count -gt 0) { $out['goalPreferences#REMOVE'] = $drop }
        $out['goalPreferences'] = @(foreach ($k in $Broker.AddPreferences.Keys) { [pscustomobject][ordered]@{ key = $k; value = $Broker.AddPreferences[$k] } })
        [pscustomobject]$out
    }
    return @{ repository = @([ordered]@{ id = $Broker.RoleId; roleLevels = @($levels) }) }
}
