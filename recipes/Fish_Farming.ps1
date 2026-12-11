# SPDX-License-Identifier: MIT  (Copyright (c) 2026 phrontisteries; see LICENSE)
# Fish_Farming is mostly a source recipe (recipes\Fish_Farming\*.json). Built here:
#  - the fish-farm model, once the custom one is built (unity\README.md); until then the saltpeter pit;
#  - the fish-feed ingredient category.
#
# Fish feed category: each fish recipe has ONE feed slot, so that "Until you have" (which counts the item named
# like the recipe) works and every feed is a choice in the order's filter. A slot accepts one category, and
# dung, vegetables and animal feed share none. The slot uses the game's Meat category (16): no recipe, storage
# filter, diet or game code reads it (checked in 1.2.24). Meat and human meat already have it; the other feeds
# get it added, and the other Meat items (trout, pike, smoked goods) lose it, so the category is exactly the
# feeds: an order's ingredient filter covers every ingredient line, so unticking trout as feed would also stop
# the 10 trout the recipe needs. A category must be one the game names: an unnamed flag crashes the lookup.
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
    $feeds = Get-FishFeedIds $RawJson
    foreach ($id in $feeds) {
        if (-not ($RawJson.repository | Where-Object { $_.id -eq $id })) { throw "Fish feed: '$id' not found in Resources.json" }
    }
    # Only the Meat flag changes; every other flag is kept
    $out = foreach ($r in $RawJson.repository) {
        $cat = [int]$r.category
        $isFeed = $feeds -contains $r.id
        $inCat = ($cat -band $FishFeed.Category) -ne 0
        if ($isFeed -and -not $inCat) { [pscustomobject][ordered]@{ id = $r.id; category = ($cat -bor $FishFeed.Category) } }
        elseif (-not $isFeed -and $inCat) { [pscustomobject][ordered]@{ id = $r.id; category = ($cat -band (-bnot $FishFeed.Category)) } }
    }
    Write-Host "($(@($out).Count) categories set) " -NoNewline
    return @{ repository = @($out) }
}
