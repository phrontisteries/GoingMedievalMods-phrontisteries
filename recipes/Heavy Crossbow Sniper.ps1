# SPDX-License-Identifier: MIT  (Copyright (c) 2026 phrontisteries; see LICENSE)
# Heavy Crossbow Sniper: the heavy crossbow becomes a long-range sniper weapon, and NPCs (raiders, other
# factions) no longer spawn with it. Both files are rebuilt from the CURRENT game data on every build.

$script:Sniper = [ordered]@{
    WeaponId  = "heavy_crossbow"
    # Primary (shooting) mode. Only these fields change; every other field keeps the game's value.
    Primary   = [ordered]@{
        damage           = 360     # vanilla 36
        ignoresArmor     = 1       # vanilla 0.92
        armorDamage      = 0       # vanilla 0.5
        buildingDamage   = 0
        precision        = 1
        precisionFalloff = 0       # vanilla 0.01 per metre
        range            = 45      # vanilla 25
        attackSpeed      = 1       # time between shots; vanilla 13.5
        projectileSpeed  = 13      # vanilla 1.3
        hpLossPerUse     = 0       # no wear; vanilla 1
        loseHpOnMiss     = $false
    }
    # Secondary (melee bash) mode
    Secondary = [ordered]@{
        damage         = 80        # vanilla 8
        ignoresArmor   = 1
        armorDamage    = 0
        buildingDamage = 0
        attackSpeed    = 1         # vanilla 6.3
        hpLossPerUse   = 0
        loseHpOnMiss   = $false
    }
    MeleeCover  = 1                # vanilla 0.25
    RangedCover = 1                # vanilla 0
}

function Set-HeavyCrossbowSniper_ModInfo {
    return @{
        name = "Heavy Crossbow Sniper"
        tags = @("General")   # the game only knows General, Localization, Scenario, Character, Map
    }
}

function Build-HeavyCrossbowSniper_Equipment {
    param( [Parameter(Mandatory)]$RawJson )
    $vanilla = $RawJson.repository | Where-Object { $_.id -eq $Sniper.WeaponId }
    if (-not $vanilla) { throw "'$($Sniper.WeaponId)' not found in Equipment.json" }
    # Only the fields set above. The game merges nested objects field by field, so the weapon modes keep
    # every other vanilla field (projectile, wound effects, sounds...).
    return @{ repository = @([ordered]@{
        id                  = $Sniper.WeaponId
        primaryWeaponMode   = [pscustomobject]$Sniper.Primary
        secondaryWeaponMode = [pscustomobject]$Sniper.Secondary
        meleeCover          = $Sniper.MeleeCover
        rangedCover         = $Sniper.RangedCover
    }) }
}

function Build-HeavyCrossbowSniper_NPCPresets {
    param( [Parameter(Mandatory)]$RawJson )
    # Each preset whose item groups offer the weapon (any quality/material, e.g. "sturdy_wood_heavy_crossbow").
    # Item groups have no id, so the game matches them by their first field, "groupName", and archers have two
    # groups named "weapon" (shields, then bows): a merged group would always land on the shields. Instead the
    # exact vanilla group is removed (#REMOVE compares whole items) and added back without the weapon (#APPEND).
    $suffix = "_$($Sniper.WeaponId)"
    $out = @()
    foreach ($preset in $RawJson.repository) {
        $remove = @(); $append = @()
        foreach ($g in @($preset.itemGroups)) {
            if (-not ($g.PSObject.Properties.Name -contains 'equipment')) { continue }
            $keep = @($g.equipment | Where-Object { -not ([string]$_).EndsWith($suffix) })
            if ($keep.Count -eq @($g.equipment).Count) { continue }
            if ($keep.Count -eq 0) { throw "Preset '$($preset.id)' group '$($g.groupName)' would be left with no equipment" }
            $new = New-DeepCopy $g
            $new.equipment = $keep
            $remove += $g; $append += $new
        }
        if ($remove.Count -gt 0) {
            $out += [ordered]@{ id = $preset.id; 'itemGroups#REMOVE' = @($remove); 'itemGroups#APPEND' = @($append) }
        }
    }
    Write-Host "($($out.Count) presets) " -NoNewline
    return @{ repository = $out }
}
