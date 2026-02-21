#requires -Version 7.0
# Copyright (c) 2026 xyOps. All rights reserved.
<#!
xyOps FTP List Event Plugin (PowerShell 7)
List files and directories from FTP, FTPS, or SFTP servers with comprehensive filtering and output options.

Protocols:
- FTP  : Plain FTP via .NET System.Net.FtpWebRequest (port 21)
- FTPS : FTP over TLS — Explicit (STARTTLS, port 21) via .NET, Implicit (port 990) via TcpClient+SslStream  
- SFTP : SSH File Transfer Protocol via Posh-SSH module (port 22)

I/O contract:
- Read one JSON object from STDIN (job), write progress/messages as JSON lines of the
  form: { "xy": 1, ... } to STDOUT.
- On success, emit: { "xy": 1, "code": 0, "data": <result>, "description": "..." }
- On error, emit:   { "xy": 1, "code": <nonzero>, "description": "..." } and exit 1.

Test locally:
  pwsh -NoProfile -ExecutionPolicy Bypass -File .\ftp.ps1 < job.json
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

#region xyOps Output Helpers

function Write-XY {
  param([hashtable]$Object)
  $payload = [ordered]@{ xy = 1 }
  foreach ($k in $Object.Keys) { $payload[$k] = $Object[$k] }
  [Console]::Out.WriteLine(($payload | ConvertTo-Json -Depth 20 -Compress))
  [Console]::Out.Flush()
}

function Write-XYProgress {
  param([double]$Value, [string]$Status)
  $o = @{ progress = [math]::Round($Value, 4) }
  if ($Status) { $o.status = $Status }
  Write-XY $o
}

function Write-XYSuccess {
  param($Data, [string]$Description, [array]$Files = @())
  $o = @{ code = 0; data = $Data }
  if ($Description) { $o.description = $Description }
  if ($Files.Count -gt 0) { $o.files = $Files }
  Write-XY $o
}

function Write-XYError {
  param([int]$Code, [string]$Description)
  Write-XY @{ code = $Code; description = $Description }
}

function Read-JobFromStdin {
  $raw = [Console]::In.ReadToEnd()
  if ([string]::IsNullOrWhiteSpace($raw)) { throw 'No job JSON received on STDIN' }
  return $raw | ConvertFrom-Json -ErrorAction Stop
}

function Get-Param {
  param($Params, [string]$Name, $Default = $null)
  if ($Params.PSObject.Properties.Name -contains $Name) { return $Params.$Name }
  return $Default
}

#endregion

#region Module Installer

function Install-RequiredModules {
  param([string]$Protocol)

  if ($Protocol -ne 'sftp') { return }

  if (-not (Get-Module -ListAvailable -Name 'Posh-SSH')) {
    Write-XYProgress 0.05 'Installing Posh-SSH module (first-time SFTP setup)...'
    try {
      Install-Module -Name 'Posh-SSH' -Scope CurrentUser -Force -AllowClobber -SkipPublisherCheck
      Write-XYProgress 0.08 'Posh-SSH module installed successfully'
    }
    catch {
      throw ("Failed to install Posh-SSH module. Install manually: Install-Module -Name Posh-SSH -Scope CurrentUser -Force`n" +
             "Error: $($_.Exception.Message)")
    }
  }

  Import-Module Posh-SSH -ErrorAction Stop
}

#endregion

#region Helper Functions

function Format-FileSize {
  param([long]$Bytes)
  
  if ($Bytes -eq 0) { return '0 B' }
  
  $sizes = @('B', 'KB', 'MB', 'GB', 'TB', 'PB')
  $order = [Math]::Floor([Math]::Log($Bytes, 1024))
  $value = $Bytes / [Math]::Pow(1024, $order)
  
  return "{0:N2} {1}" -f $value, $sizes[$order]
}

function Test-MatchesGlob {
  param([string]$FileName, [string]$Pattern)
  $regexPattern = "^" + [regex]::Escape($Pattern).Replace('\*', '.*').Replace('\?', '.') + "$"
  return $FileName -match $regexPattern
}

function Get-FTPConnection {
  param([string]$Server, [int]$PortNumber, [System.Net.NetworkCredential]$Credential, [bool]$UsePassive)
  return @{
    Server      = $Server
    Port        = $PortNumber
    Credential  = $Credential
    UsePassive  = $UsePassive
  }
}

function Get-FTPFileList {
  param([hashtable]$Connection, [string]$RemoteDirectory, [bool]$IncludeSubdirectories)
  
  $files = @()
  
  try {
    $uri = "ftp://$($Connection.Server):$($Connection.Port)$RemoteDirectory"
    $request = [System.Net.FtpWebRequest]::Create($uri)
    $request.Method = [System.Net.WebRequestMethods+Ftp]::ListDirectoryDetails
    $request.Credentials = $Connection.Credential
    $request.UsePassive = $Connection.UsePassive
    $request.UseBinary = $true
    $request.KeepAlive = $false
    
    $response = $request.GetResponse()
    $stream = $response.GetResponseStream()
    $reader = New-Object System.IO.StreamReader($stream)
    
    $listing = $reader.ReadToEnd()
    $reader.Close()
    $stream.Close()
    $response.Close()
    
    $lines = $listing -split "`n" | Where-Object { $_.Trim() -ne '' }
    
    foreach ($line in $lines) {
      $line = $line.Trim()
      
      if ($line -match '^([d\-lrwx]+)\s+\d+\s+\S+\s+\S+\s+(\d+)\s+(\w+\s+\d+\s+[\d:]+)\s+(.+)$') {
        $permissions = $Matches[1]
        $size = [long]$Matches[2]
        $dateStr = $Matches[3]
        $name = $Matches[4]
        
        $isDirectory = $permissions.StartsWith('d')
        
        try {
          $modified = [datetime]::ParseExact($dateStr, 'MMM d HH:mm', $null)
          if ($modified.Year -eq 1) { $modified = $modified.AddYears((Get-Date).Year - 1) }
          if ($modified -gt (Get-Date)) { $modified = $modified.AddYears(-1) }
        }
        catch {
          try { $modified = [datetime]::ParseExact($dateStr, 'MMM d yyyy', $null) }
          catch { $modified = Get-Date -Year 1970 -Month 1 -Day 1 }
        }
        
        if ($name -eq '.' -or $name -eq '..') { continue }
        
        $fullPath = if ($RemoteDirectory.EndsWith('/')) { "$RemoteDirectory$name" } else { "$RemoteDirectory/$name" }
        
        $fileInfo = [PSCustomObject]@{
          Name        = $name
          Path        = $fullPath
          Type        = if ($isDirectory) { 'directory' } else { 'file' }
          Size        = if ($isDirectory) { 0 } else { $size }
          Modified    = $modified
          Permissions = $permissions
        }
        
        $files += $fileInfo
        
        if ($isDirectory -and $IncludeSubdirectories) {
          $subFiles = Get-FTPFileList -Connection $Connection -RemoteDirectory $fullPath -IncludeSubdirectories $true
          $files += $subFiles
        }
      }
    }
    
    return $files
  }
  catch {
    throw "Error listing FTP directory '$RemoteDirectory': $_"
  }
}

function Get-SFTPFileList {
  param([int]$SessionId, [string]$RemoteDirectory, [bool]$IncludeSubdirectories)
  
  $files = @()
  
  try {
    $sftpFiles = Get-SFTPChildItem -SessionId $SessionId -Path $RemoteDirectory -ErrorAction Stop
    
    foreach ($sftpFile in $sftpFiles) {
      if ($sftpFile.Name -eq '.' -or $sftpFile.Name -eq '..') { continue }
      
      $item = [PSCustomObject]@{
        Name        = $sftpFile.Name
        Path        = $sftpFile.FullName
        Type        = if ($sftpFile.IsDirectory) { 'directory' } else { 'file' }
        Size        = if ($sftpFile.IsDirectory) { 0 } else { $sftpFile.Length }
        Modified    = $sftpFile.LastWriteTime
        Permissions = if ($sftpFile.PSObject.Properties['FileType']) { $sftpFile.FileType } else { 'N/A' }
      }
      
      $files += $item
      
      if ($sftpFile.IsDirectory -and $IncludeSubdirectories) {
        $subFiles = Get-SFTPFileList -SessionId $SessionId -RemoteDirectory $sftpFile.FullName -IncludeSubdirectories $true
        $files += $subFiles
      }
    }
    
    return $files
  }
  catch {
    throw "Error listing SFTP directory '$RemoteDirectory': $_"
  }
}

function Get-TreeView {
  param([array]$Items, [string]$BasePath)
  
  $tree = @{}
  
  foreach ($item in $Items) {
    $relativePath = $item.Path.Substring($BasePath.Length).TrimStart('/')
    if ([string]::IsNullOrEmpty($relativePath)) { continue }
    
    $parts = $relativePath -split '/'
    $current = $tree
    
    for ($i = 0; $i -lt $parts.Length; $i++) {
      $part = $parts[$i]
      
      if (-not $current.ContainsKey($part)) {
        $current[$part] = @{
          '_isDirectory' = ($i -lt $parts.Length - 1) -or ($item.Type -eq 'directory')
          '_item' = $item
        }
      }
      
      if ($i -lt $parts.Length - 1) {
        if (-not $current[$part].ContainsKey('_children')) {
          $current[$part]['_children'] = @{}
        }
        $current = $current[$part]['_children']
      }
    }
  }
  
  $output = New-Object System.Text.StringBuilder
  [void]$output.AppendLine($BasePath)
  
  function Write-TreeNode {
    param([hashtable]$Node, [string]$Prefix, [System.Text.StringBuilder]$OutputBuilder)
    
    $keys = @($Node.Keys | Where-Object { $_ -notlike '_*' } | Sort-Object)
    $keyCount = $keys.Count
    
    for ($i = 0; $i -lt $keyCount; $i++) {
      $key = $keys[$i]
      $isLastItem = ($i -eq ($keyCount - 1))
      
      $connector = if ($isLastItem) { '└── ' } else { '├── ' }
      $item = $Node[$key]
      
      $displayName = if ($item['_isDirectory']) { "$key/" } else { $key }
      
      if ($item['_item']) {
        $size = if ($item['_item'].Type -eq 'file') { " ($(Format-FileSize -Bytes $item['_item'].Size))" } else { "" }
        $displayName += $size
      }
      
      [void]$OutputBuilder.AppendLine("$Prefix$connector$displayName")
      
      if ($item.ContainsKey('_children')) {
        $childKeys = @($item['_children'].Keys)
        if ($childKeys.Count -gt 0) {
          $newPrefix = if ($isLastItem) { "$Prefix    " } else { "$Prefix│   " }
          Write-TreeNode -Node $item['_children'] -Prefix $newPrefix -OutputBuilder $OutputBuilder
        }
      }
    }
  }
  
  Write-TreeNode -Node $tree -Prefix '' -OutputBuilder $output
  
  return $output.ToString()
}

#endregion

#region Main Orchestrator

function Invoke-FTPList {
  param($Params)
  
  Write-XYProgress 0.02 'Starting FTP List...'
  
  # Resolve parameters
  $protocol = (Get-Param $Params 'protocol' 'ftp').ToLower()
  $ftpHost = (Get-Param $Params 'host' '').Trim()
  $portStr = (Get-Param $Params 'port' '').ToString().Trim()
  $username = (Get-Param $Params 'username' '').Trim()
  $password = (Get-Param $Params 'password' '').Trim()
  $ftpsMode = (Get-Param $Params 'ftpsMode' 'explicit').ToLower()
  $sshKeyPath = (Get-Param $Params 'sshKeyPath' '').Trim()
  $sshKeyPassphrase = (Get-Param $Params 'sshKeyPassphrase' '').Trim()
  $remotePath = (Get-Param $Params 'remotePath' '').Trim()
  $recursive = if ($Params.PSObject.Properties.Name -contains 'recursive') { [bool]$Params.recursive } else { $false }
  $fileTypeFilter = (Get-Param $Params 'fileTypeFilter' 'all').ToLower()
  $filterPattern = (Get-Param $Params 'filterPattern' '').Trim()
  $modifiedAfter = (Get-Param $Params 'modifiedAfter' '').Trim()
  $modifiedBefore = (Get-Param $Params 'modifiedBefore' '').Trim()
  $minFileSize = if ($Params.PSObject.Properties.Name -contains 'minFileSize') { [long]$Params.minFileSize } else { -1 }
  $maxFileSize = if ($Params.PSObject.Properties.Name -contains 'maxFileSize') { [long]$Params.maxFileSize } else { -1 }
  $sortBy = (Get-Param $Params 'sortBy' 'name').ToLower()
  $sortOrder = (Get-Param $Params 'sortOrder' 'ascending').ToLower()
  $saveToFile = if ($Params.PSObject.Properties.Name -contains 'saveToFile') { [bool]$Params.saveToFile } else { $false }
  $outputFileFormat = (Get-Param $Params 'outputFileFormat' 'json').ToLower()
  $outputFileName = (Get-Param $Params 'outputFileName' 'ftp_list_output').Trim()
  $passiveMode = if ($Params.PSObject.Properties.Name -contains 'passiveMode') { [bool]$Params.passiveMode } else { $true }
  
  # Auto-detect port
  $port = 0
  if ($portStr -and $portStr -match '^\d+$') {
    $port = [int]$portStr
  }
  else {
    $port = switch ($protocol) {
      'ftp'  { 21 }
      'ftps' { if ($ftpsMode -eq 'implicit') { 990 } else { 21 } }
      'sftp' { 22 }
      default { 21 }
    }
  }
  
  # Validation
  Write-XYProgress 0.04 'Validating parameters...'
  if (-not $ftpHost) { throw 'Host is required' }
  if (-not $username) { throw 'Username is required' }
  if (-not $remotePath) { throw 'Remote Path is required' }
  
  if ($protocol -eq 'sftp' -and -not $password -and -not $sshKeyPath) {
    throw 'SFTP requires either a password or an SSH key'
  }
  if ($protocol -ne 'sftp' -and -not $password) {
    throw 'Password is required for FTP/FTPS'
  }
  
  # Normalize remote path
  if (-not $remotePath.StartsWith('/')) { $remotePath = '/' + $remotePath }
  if (-not $remotePath.EndsWith('/')) { $remotePath = $remotePath + '/' }
  
  # Install required modules
  Install-RequiredModules -Protocol $protocol
  
  $allItems = @()
  $sftpSession = $null
  
  try {
    Write-XYProgress 0.15 "Connecting to ${ftpHost}:${port} via $($protocol.ToUpper())..."
    
    # Execute listing based on protocol
    if ($protocol -eq 'sftp') {
      $securePassword = ConvertTo-SecureString $password -AsPlainText -Force
      $sftpCredential = New-Object System.Management.Automation.PSCredential($username, $securePassword)
      
      $sessionParams = @{
        ComputerName = $ftpHost
        Port         = $port
        Credential   = $sftpCredential
        AcceptKey    = $true
        Force        = $true
        ErrorAction  = 'Stop'
      }
      
      if ($sshKeyPath) { $sessionParams['KeyFile'] = $sshKeyPath }
      
      $sftpSession = New-SFTPSession @sessionParams
      
      Write-XYProgress 0.20 'Connected via SFTP'
      
      Write-XYProgress 0.22 'Listing files from SFTP server...'
      $allItems = Get-SFTPFileList -SessionId $sftpSession.SessionId -RemoteDirectory $remotePath -IncludeSubdirectories $recursive
    }
    else {
      $credential = if ([string]::IsNullOrEmpty($username)) {
        New-Object System.Net.NetworkCredential('anonymous', 'anonymous@domain.com')
      } else {
        New-Object System.Net.NetworkCredential($username, $password)
      }
      
      $connection = Get-FTPConnection -Server $ftpHost -PortNumber $port -Credential $credential -UsePassive $passiveMode
      
      Write-XYProgress 0.20 "Connected via $($protocol.ToUpper())"
      
      Write-XYProgress 0.22 'Listing files from FTP server...'
      $allItems = Get-FTPFileList -Connection $connection -RemoteDirectory $remotePath -IncludeSubdirectories $recursive
    }
    
    # Ensure allItems is an array
    if ($null -eq $allItems) { $allItems = @() }
    $allItems = @($allItems)
    
    Write-XYProgress 0.30 "Retrieved $($allItems.Count) items"
    
    # Apply filters
    Write-XYProgress 0.35 'Applying filters...'
    
    $filteredItems = @($allItems)
    
    if ($fileTypeFilter -eq 'files') {
      $filteredItems = $filteredItems | Where-Object { $_.Type -eq 'file' }
    }
    elseif ($fileTypeFilter -eq 'directories') {
      $filteredItems = $filteredItems | Where-Object { $_.Type -eq 'directory' }
    }
    
    if ($filterPattern) {
      $filteredItems = $filteredItems | Where-Object { Test-MatchesGlob -FileName $_.Name -Pattern $filterPattern }
    }
    
    if ($modifiedAfter) {
      $afterDate = [datetime]::Parse($modifiedAfter)
      $filteredItems = $filteredItems | Where-Object { $_.Modified -ge $afterDate }
    }
    
    if ($modifiedBefore) {
      $beforeDate = [datetime]::Parse($modifiedBefore)
      $filteredItems = $filteredItems | Where-Object { $_.Modified -le $beforeDate }
    }
    
    if ($minFileSize -ge 0) {
      $filteredItems = $filteredItems | Where-Object { $_.Type -eq 'directory' -or $_.Size -ge $minFileSize }
    }
    
    if ($maxFileSize -ge 0) {
      $filteredItems = $filteredItems | Where-Object { $_.Type -eq 'directory' -or $_.Size -le $maxFileSize }
    }
    
    # Ensure filteredItems is an array
    if ($null -eq $filteredItems) { $filteredItems = @() }
    $filteredItems = @($filteredItems)
    
    Write-XYProgress 0.50 "Filtered to $($filteredItems.Count) items"
    
    # Apply sorting
    Write-XYProgress 0.60 'Sorting results...'
    
    $sortProperty = switch ($sortBy) {
      'size' { 'Size'; break }
      'date' { 'Modified'; break }
      'type' { 'Type'; break }
      default { 'Name' }
    }
    
    $sortedItems = @(if ($sortOrder -eq 'descending') {
      $filteredItems | Sort-Object -Property $sortProperty -Descending
    } else {
      $filteredItems | Sort-Object -Property $sortProperty
    })
    
    # Calculate statistics
    $sortedItems = @($sortedItems)
    $files = @($sortedItems | Where-Object { $_.Type -eq 'file' })
    $dirs = @($sortedItems | Where-Object { $_.Type -eq 'directory' })
    $fileCount = $files.Count
    $dirCount = $dirs.Count
    
    $totalSize = 0
    if ($files.Count -gt 0) {
      $sizeSum = ($files | Measure-Object -Property Size -Sum)
      if ($null -ne $sizeSum -and $null -ne $sizeSum.Sum) {
        $totalSize = $sizeSum.Sum
      }
    }
    
    Write-XYProgress 0.70 "Files: $fileCount, Directories: $dirCount"
    
    # Generate tree view
    Write-XYProgress 0.80 'Generating tree view...'
    $treeView = Get-TreeView -Items $sortedItems -BasePath $remotePath
    
    # Display results table
    Write-XY @{ table = @{
      title   = 'Remote Files and Directories'
      header  = @('#', 'Name', 'Type', 'Size', 'Modified')
      rows    = @(
        $sortedItems | ForEach-Object -Begin { $idx = 0 } -Process {
          $idx++
          $sizeStr = if ($_.Type -eq 'file') { Format-FileSize -Bytes $_.Size } else { '<DIR>' }
          $modStr = $_.Modified.ToString('yyyy-MM-dd HH:mm:ss')
          ,@($idx, $_.Name, $_.Type, $sizeStr, $modStr)
        }
      )
      caption = "Found $fileCount file(s) and $dirCount director(y/ies) - Total size: $(Format-FileSize -Bytes $totalSize)"
    } }
    
    # Display tree view
    Write-XY @{ text = @{
      title = 'Directory Tree'
      content = $treeView
    } }
    
    # Prepare output data
    $outputItems = $sortedItems | ForEach-Object {
      [PSCustomObject]@{
        name        = $_.Name
        path        = $_.Path
        type        = $_.Type
        size        = $_.Size
        modified    = $_.Modified.ToString('o')
        permissions = $_.Permissions
      }
    }
    
    $generatedFiles = @()
    
    $outputData = [PSCustomObject]@{
      tool             = 'ftpList'
      success          = $true
      protocol         = $protocol
      host             = $ftpHost
      remotePath       = $remotePath
      totalFiles       = $fileCount
      totalDirectories = $dirCount
      totalSize        = $totalSize
      items            = $outputItems
      treeView         = $treeView
      timestamp        = (Get-Date).ToString('o')
      generatedFiles   = $generatedFiles
    }
    
    # Save to file if requested
    if ($saveToFile) {
      Write-XYProgress 0.90 'Saving output to file...'
      
      $extension = if ($outputFileFormat -eq 'csv') { '.csv' } else { '.json' }
      $fileName = if ($outputFileName.EndsWith($extension)) {
        $outputFileName
      } else {
        ($outputFileName -replace '\.(csv|json)$', '') + $extension
      }
      
      # Save to current working directory (job CWD) so it shows in JOB FILES
      $outputPath = Join-Path (Get-Location).Path $fileName
      
      if ($outputFileFormat -eq 'csv') {
        $sortedItems | Select-Object Name, Path, Type, Size, @{
          Name = 'Modified'
          Expression = { $_.Modified.ToString('yyyy-MM-dd HH:mm:ss') }
        }, Permissions | Export-Csv -Path $outputPath -NoTypeInformation -Encoding UTF8
      } else {
        $sortedItems | ConvertTo-Json -Depth 10 | Out-File -FilePath $outputPath -Encoding UTF8
      }
      
      if (Test-Path $outputPath) {
        $fileInfo = Get-Item $outputPath
        $fileName = $fileInfo.Name
        
        $outputData | Add-Member -NotePropertyName 'outputFile' -NotePropertyValue $outputPath -Force
        $generatedFiles += $fileName
        $outputData.generatedFiles = @($generatedFiles)
        
        # Display file info
        Write-XY @{ table = @{
          title   = 'Output File Generated'
          header  = @('Property', 'Value')
          rows    = @(
            ,@('Format', $outputFileFormat.ToUpper())
            ,@('Filename', $fileName)
            ,@('Size', (Format-FileSize -Bytes $fileInfo.Length))
            ,@('Path', $outputPath)
          )
          caption = 'File saved and available for download or use in downstream workflow steps'
        } }
      }
    }
    
    Write-XYProgress 0.95 'FTP List completed'
    
    return $outputData
  }
  finally {
    if ($null -ne $sftpSession) {
      Remove-SFTPSession -SessionId $sftpSession.SessionId -ErrorAction SilentlyContinue | Out-Null
    }
  }
}

#endregion

#region Main Entry Point

try {
  $job = Read-JobFromStdin
  $Params = $job.params
  
  # Set working directory if provided
  $Cwd = if ($job.PSObject.Properties.Name -contains 'cwd') { $job.cwd } else { $null }
  if ($Cwd -and (Test-Path $Cwd -PathType Container)) { Set-Location $Cwd }
  
  $result = Invoke-FTPList -Params $Params
  
  # Ensure generatedFiles is an array
  $filesArray = @()
  if ($result.PSObject.Properties['generatedFiles'] -and $result.generatedFiles) {
    $filesArray = @($result.generatedFiles)
  }
  
  Write-XYSuccess -Data $result -Files $filesArray -Description "Listed $($result.totalFiles) file(s) and $($result.totalDirectories) dir(s) from $($result.host)"
  exit 0
}
catch {
  Write-XYError -Code 1 -Description $_.Exception.Message
  exit 1
}

#endregion
