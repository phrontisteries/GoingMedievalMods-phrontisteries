# SPDX-License-Identifier: MIT  (Copyright (c) 2026 phrontisteries; see LICENSE)
$caravanTravelDurationMultiplier = 0.01
function Set-FasterRegionTravel_ModInfo {
    # Process will use first available: HERE, existing ModInfo.json (auto-versioning), lastly as generic defaults
    return @{
        # id          = "phrontisteries.FasterRegionTravel"
        # name        = "Faster Region Travel"
        description = @"
Speed of travel "caravans" in the region, multiplier: $caravanTravelDurationMultiplier
"@
        # author      = "phrontisteries"
        # modVersion  = "0.99.99.99"
        # gameVersion = "1.0.46"
        tags        = @("General")
    }
}
function Build-FasterRegionTravel_DateTimeSettings {
    param( [Parameter(Mandatory)]$RawJson )

    # Only the changed field goes in the mod; every other season field keeps its vanilla value.
    # The game matches list items by "id", or by the value of their FIRST field when there is no id.
    # Seasons have no id and start with "name", so each entry below merges into the vanilla season
    # of the same name. "name" must stay first: PSCustomObject keeps field order when written.
    $seasons = foreach ($season in $RawJson.seasons) {
        $first = @($season.PSObject.Properties)[0].Name
        if ($first -ne 'name') { throw "DateTimeSettings seasons now start with '$first', not 'name': review the matching before rebuilding." }
        [pscustomobject]@{
            name                            = $season.name
            caravanTravelDurationMultiplier = $caravanTravelDurationMultiplier
        }
    }

    return [pscustomobject]@{ seasons = @($seasons) }
}
