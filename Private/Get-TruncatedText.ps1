# Cuts text down to Length characters, with ... on the end to show something is missing
function Get-TruncatedText
{
    Param(
        [string]$Text,
        [int]$Length
    )

    if ($Text.Length -le $Length) { return $Text }
    if ($Length -le 3) { return $Text.Substring(0, [Math]::Max(0, $Length)) }

    $Text.Substring(0, $Length - 3) + "..."
}
