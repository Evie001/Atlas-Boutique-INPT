# Lancer dans Windows PowerShell avec authentification integree.
param([string]$Instance='.', [string]$Sortie="$PSScriptRoot\mesures")
$ErrorActionPreference='Stop'
New-Item -ItemType Directory -Force -Path $Sortie | Out-Null
$c=New-Object System.Data.SqlClient.SqlConnection "Data Source=$Instance;Initial Catalog=AtlasBoutique;Integrated Security=true;TrustServerCertificate=true;Application Name=AtlasBanc"
$journal=New-Object System.Collections.Generic.List[string]
$c.add_InfoMessage({param($sender,$e) $journal.Add($e.Message)})
$i=0
try {
 $c.Open()
 $s=Get-Content -Raw -Encoding UTF8 "$PSScriptRoot\sql\11_optimisations.sql"
 $res=foreach($batch in ($s -split '(?im)^\s*GO\s*$')){
  if(!$batch.Trim()){continue}
  $journal.Clear()
  $cmd=$c.CreateCommand()
  $cmd.CommandTimeout=180
  $cmd.CommandText="SET LANGUAGE us_english; "+$batch
  $r=$cmd.ExecuteReader()
  $plan=$null
  do {
   while($r.Read()){
    if($r.GetName(0) -eq 'N'){$v=$r[0]}
    elseif($r.GetName(0) -match 'Showplan'){$plan=$r[0].ToString()}
   }
  }while($r.NextResult())
  $r.Close()
  if($plan){
   $tag='P'+[math]::Floor($i/2+1)+@('_avant','_apres')[$i%2]
   if($i%2 -eq 0){$initial=$v} elseif($initial -ne $v){throw "Resultats differents $tag"}
   $i++
   [IO.File]::WriteAllText("$Sortie\$tag.sqlplan",$plan,[Text.Encoding]::Unicode)
   $journal | Set-Content -Encoding UTF8 "$Sortie\$tag.txt"
   $reads=0
   foreach($m in [regex]::Matches(($journal -join ' '),'(?<!lob )logical reads (\d+)')){$reads+=[int]$m.Groups[1].Value}
   [pscustomobject]@{Essai=$tag;Resultat=$v;Lectures=$reads}
  }
 }
 if($i -ne 8){throw "Plans absents : $i / 8"}
 $res | Export-Csv -NoTypeInformation -Encoding UTF8 "$Sortie\mesures.csv"
 $res
} finally {$c.Dispose()}
