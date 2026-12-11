# SPDX-License-Identifier: MIT  (Copyright (c) 2026 phrontisteries; see LICENSE)
# Fish_Farming is mostly a source recipe (recipes\Fish_Farming\*.json). Built here:
#  - the fish-farm model, once the custom one is built (unity\README.md); until then the saltpeter pit;
#  - the fish-feed ingredient category and which items start ticked in the fish recipes' filter.
#
# Fish feed category: each fish recipe has ONE feed slot, so that "Until you have" (which counts the item named
# like the recipe) works and every feed is a choice in the order's filter. A slot accepts one category, and
# dung, vegetables and animal feed share none. The slot uses the game's Meat category (16): no recipe, storage
# filter, diet or game code reads it (checked in 1.2.24). Meat and human meat already have it; the other feeds
# get it added. A category must be one the game names: an unnamed flag crashes the ingredient lookup.
# Other Meat items (trout, pike, smoked goods) stay in the filter but start unticked.
$FishFeed = @{
    Category = 16                                                           # CtgMeat
    Items    = @("dung", "animal_feed", "meat", "meat_human", "meat_rot", "vegetable_rot")  # plus every vegetable
}

function Build-Fish_Farming_BaseBuildingRepository {
    param( [Parameter(Mandatory)]$RawJson )
    $out = Build-FromSource -SourcePath (Join-Path $Global:RecipesRoot "Fish_Farming\BaseBuildingRepository.json") -RawJson $RawJson
    if (Test-ModAddressables "Fish_Farming") {
        $farm = $out.repository | Where-Object { $_.id -eq "fish_farm" }
        Set-ModelMesh -Model $farm -Mesh "phrontisteries_fish_farm" -Texture "phrontisteries_fish_farm_palette"
    }
    return $out
}

function Get-FishFeedIds {
    param( [Parameter(Mandatory)]$Resources )
    $vegetables = @($Resources.repository | Where-Object { ([int]$_.category -band 1) -ne 0 } | ForEach-Object { $_.id })
    return @(@($FishFeed.Items) + $vegetables | Select-Object -Unique)
}

function Build-Fish_Farming_Resources {
    param( [Parameter(Mandatory)]$RawJson )
    $out = foreach ($id in (Get-FishFeedIds $RawJson)) {
        $r = $RawJson.repository | Where-Object { $_.id -eq $id } | Select-Object -First 1
        if (-not $r) { throw "Fish feed: '$id' not found in Resources.json" }
        if (([int]$r.category -band $FishFeed.Category) -ne 0) { continue }   # already in the category
        # Only the category changes; every existing flag is kept
        [pscustomobject][ordered]@{ id = $r.id; category = ([int]$r.category -bor $FishFeed.Category) }
    }
    Write-Host "($(@($out).Count) feeds flagged) " -NoNewline
    return @{ repository = @($out) }
}

function Build-Fish_Farming_Production {
    param( [Parameter(Mandatory)]$RawJson )
    $out = Build-FromSource -SourcePath (Join-Path $Global:RecipesRoot "Fish_Farming\Production.json") -RawJson $RawJson
    $resources = Get-JSONGameFile "Resources.json"
    $feeds = Get-FishFeedIds $resources
    # Items already in the category that are not feed (the fish themselves, smoked goods) start unticked
    $notFeed = @($resources.repository | Where-Object { ([int]$_.category -band $FishFeed.Category) -ne 0 -and $feeds -notcontains $_.id } | ForEach-Object { $_.id })
    foreach ($r in $out.repository) {
        if (@($r.recipe | Where-Object { [string]$_.key -eq [string]$FishFeed.Category }).Count -eq 0) { continue }
        $r | Add-Member -NotePropertyName forbiddenOnStart -NotePropertyValue $notFeed -Force
    }
    return $out
}
