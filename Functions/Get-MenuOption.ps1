function Get-MenuOption
{
<#
.Synopsis
   Get the menu options
.DESCRIPTION
   Returns a PSCustomObject with all menu options. This CmdLet has no parameters
.EXAMPLE
   C:> Get-MenuOption

   Returns the options as they are set at the moment, see Set-MenuOption to change them
.NOTES
   NAME: Get-MenuOption
   AUTHOR: Tore Groneng @toregroneng tore.groneng@gmail.com
   LASTEDIT: Aug 2016
   KEYWORDS: General scripting Controller Menu   
#>
[cmdletbinding()]
[OutputType([PSCustomObject])]
Param
()
    $script:MenuOptions
}