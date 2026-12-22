param($App, $Out)
$A=[System.Management.Automation.Language.Parser]; $t=$null;$e=$null
$ast=$A::ParseFile("$App/StonyAI.ps1",[ref]$t,[ref]$e); $src=[IO.File]::ReadAllText("$App/StonyAI.ps1")
$F={param($k) @($ast.FindAll({$args[0].GetType().Name -eq $k}.GetNewClosure(),$true))}
$fn=@(& $F 'FunctionDefinitionAst'); $r=[ordered]@{}
$r.fonctions=$fn.Count
$called=@{}; foreach($c in @(& $F 'CommandAst')){ $n=$c.GetCommandName(); if($n){$called[$n.ToLower()]=1} }
$ui=[IO.File]::ReadAllText("$App/ui/index.html")
$r.fonctionsJamaisAppelees=@($fn|?{ -not $called[$_.Name.ToLower()] -and ([regex]::Matches($src,'(?i)(?<![\w-])'+[regex]::Escape($_.Name)+'(?![\w-])')).Count -le 1 }|%{"$($_.Name) L$($_.Extent.StartLineNumber)"})
$r.plusLongues=@($fn|Sort-Object {$_.Extent.EndLineNumber-$_.Extent.StartLineNumber} -desc|select -first 12|%{"$($_.Name) $($_.Extent.EndLineNumber-$_.Extent.StartLineNumber+1) lignes"})
$r.catchVides=@(@(& $F 'CatchClauseAst')|?{$_.Body.Statements.Count -eq 0}).Count
$r.catchTotal=@(& $F 'CatchClauseAst').Count
$r.invokeExpression=@(@(& $F 'CommandAst')|?{$_.GetCommandName() -in 'Invoke-Expression','iex'}|%{"L$($_.Extent.StartLineNumber): $($_.Extent.Text.Substring(0,[math]::Min(140,$_.Extent.Text.Length)))"})
$r.scriptblockCreate=@([regex]::Matches($src,'\[scriptblock\]::Create\([^)]{0,80}')|%{"L$(($src.Substring(0,$_.Index) -split "`n").Count): $($_.Value)"})
$r.startProcess=@(@(& $F 'CommandAst')|?{$_.GetCommandName() -eq 'Start-Process'}|%{"L$($_.Extent.StartLineNumber): $(($_.Extent.Text -replace '\s+',' ').Substring(0,[math]::Min(190,($_.Extent.Text -replace '\s+',' ').Length)))"})
$r.boucles=@(@(& $F 'WhileStatementAst')|?{$_.Condition.Extent.Text -match '^\$true$|^1$'}|%{"L$($_.Extent.StartLineNumber): while ($($_.Condition.Extent.Text))"})
$r.webSansTimeout=@(@(& $F 'CommandAst')|?{$_.GetCommandName() -in 'Invoke-RestMethod','Invoke-WebRequest' -and $_.Extent.Text -notmatch 'TimeoutSec' -and $_.Extent.Text -notmatch '@\w+'}|%{"L$($_.Extent.StartLineNumber): $($_.Extent.Text.Substring(0,[math]::Min(120,$_.Extent.Text.Length)))"})
$r.wmiSansTimeout=@(@(& $F 'CommandAst')|?{$_.GetCommandName() -eq 'Get-CimInstance' -and $_.Extent.Text -notmatch 'OperationTimeoutSec'}).Count
$r.wmiTotal=@(@(& $F 'CommandAst')|?{$_.GetCommandName() -eq 'Get-CimInstance'}).Count
$r.httpEnClair=@([regex]::Matches($src,"http://(?!127\.0\.0\.1|localhost|schemas|www\.w3)[a-z0-9.]+")|%{$_.Value}|select -Unique)
$r.domaines=@([regex]::Matches($src,"https://([a-z0-9.-]+)")|%{$_.Groups[1].Value}|Group-Object|Sort-Object Count -desc|%{"$($_.Name) x$($_.Count)"})
$r.elevations=@([regex]::Matches($src,"(?i)-Verb\s+'?RunAs")|%{"L$(($src.Substring(0,$_.Index) -split "`n").Count)"})
# routes : méthode acceptée d'après le corps de la clause
$routes=@(); foreach($sw in @(& $F 'SwitchStatementAst')){ foreach($c in $sw.Clauses){ $k=$c.Item1.Extent.Text; if($k -match "^'(/api/[^']+)'$"){ $b=$c.Item2.Extent.Text; $routes+=[pscustomobject]@{route=$Matches[1];ligne=$c.Item1.Extent.StartLineNumber;lignes=$c.Item2.Extent.EndLineNumber-$c.Item2.Extent.StartLineNumber+1;corps=[bool]($b -match '\bBody\b');controlePost=[bool]($b -match 'HttpMethod');query=[bool]($b -match 'QueryString')} } } }
$r.routes=$routes.Count; $routes|ConvertTo-Json|Set-Content "$Out/01_ARCHITECTURE/routes.json"
# couverture des routes par les tests
$tt=(Get-ChildItem "$App/Tests" -Filter *.ps1|%{[IO.File]::ReadAllText($_.FullName)}) -join "`n"
$r.routesNonCiteesDansLesTests=@($routes|?{ -not [regex]::IsMatch($tt,[regex]::Escape($_.route)+"(?![a-z/-])")}|%{$_.route})
$r.routesNonAppeleesParInterface=@($routes|?{ -not [regex]::IsMatch($ui,[regex]::Escape($_.route)+"(?![a-z/-])") -and -not [regex]::IsMatch($src,'(FcCall[^\n]*|127\.0\.0\.1:[^\n]{0,30})'+[regex]::Escape($_.route)+"(?![a-z/-])")}|%{$_.route})
$r|ConvertTo-Json -Depth 5|Set-Content "$Out/01_ARCHITECTURE/analyse-statique.json"
$r|ConvertTo-Json -Depth 5
