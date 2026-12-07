$js = Join-Path $PSScriptRoot '..\src\wwwroot\js'
$file = Join-Path $js 'KatApp.js'
$text = [IO.File]::ReadAllText( $file )
$clean = [regex]::Replace( $text, '//# sourceMappingURL=[^\r\n]*', '' )
if ( $clean -ne $text ) { [IO.File]::WriteAllText( $file, $clean, ( New-Object Text.UTF8Encoding( $false ) ) ) }
Remove-Item ( Join-Path $js '*.map' ) -ErrorAction Ignore