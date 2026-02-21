<p align="center"><img src="https://raw.githubusercontent.com/talder/xyOps-FTP-List/refs/heads/main/logo.png" height="108" alt="xyOps FTP List Logo"/></p>
<h1 align="center">xyOps FTP List</h1>

# xyOps FTP List Event Plugin

[![Version](https://img.shields.io/badge/version-1.0.0-blue.svg)](https://github.com/xyOps/xyOps-FTP-List)
[![License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE.md)
[![PowerShell](https://img.shields.io/badge/PowerShell-7.0+-blue.svg)](https://github.com/PowerShell/PowerShell)
[![Platform](https://img.shields.io/badge/Platform-Linux%20%7C%20Windows%20%7C%20macOS-lightgrey.svg)]()

List files and directories from remote servers via **FTP**, **FTPS** (Explicit & Implicit TLS), or **SFTP** (SSH). This is an **event plugin** — use it as a step in an xyOps workflow to list, filter, and export remote file information for analysis, monitoring, or passing to downstream plugins (e.g., FTP Download).

## Disclaimer

**USE AT YOUR OWN RISK.** This software is provided "as is", without warranty of any kind, express or implied. The author and contributors are not responsible for any damages, data loss, or other issues that may arise from the use of this software. Always test in non-production environments first.

---

## Features

### Protocol Support
- **FTP** - Standard File Transfer Protocol
- **FTPS** - FTP over SSL/TLS (both Explicit and Implicit modes)
- **SFTP** - SSH File Transfer Protocol with key-based or password authentication

### Listing Capabilities
- **Recursive Listing** - Traverse subdirectories
- **File Metadata** - Retrieve filename, size, modification date, file type, permissions, and full path
- **ASCII Tree Visualization** - Beautiful directory tree display in job output

### Filtering Options
- **File Type Filter** - All items, files only, or directories only
- **Pattern Matching** - Glob patterns (e.g., `*.csv`, `report_*.txt`)
- **Date Range** - Filter by modification date (after/before)
- **Size Range** - Filter by file size (minimum/maximum in bytes)

### Sorting & Output
- **Sort By** - Name, size, modification date, or type
- **Sort Order** - Ascending or descending
- **Export Formats** - Save results to JSON or CSV file
- **Workflow Integration** - Pass file list to downstream plugins (e.g., FTP Download)

## Installation

1. Clone or download this repository to your xyOps plugins directory
2. The plugin will auto-install required dependencies when needed:
   - **Posh-SSH** module (for SFTP, auto-installed)
   - **WinSCPnet.dll** (for FTPS Implicit mode, manual installation required)

## Configuration Parameters

### Connection Parameters

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------|
| `protocol` | Select | Yes | `ftp` | Protocol to use: `ftp`, `ftps`, or `sftp` |
| `host` | Text | Yes | - | Server hostname or IP address |
| `port` | Number | No | `0` | Server port (0 = auto: FTP=21, FTPS Explicit=21, FTPS Implicit=990, SFTP=22) |
| `username` | Text | No | - | Username for authentication (empty for anonymous FTP) |
| `password` | Password | No | - | Password for authentication |
| `ftpsMode` | Select | No | `Explicit` | FTPS mode: `Explicit` or `Implicit` (FTPS only) |
| `sshKeyPath` | Text | No | - | Path to SSH private key file (SFTP only) |
| `sshKeyPassphrase` | Password | No | - | Passphrase for encrypted SSH key (SFTP only) |
| `passiveMode` | Checkbox | No | `true` | Use passive mode (FTP/FTPS only, recommended for firewalls) |

### Listing Parameters

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------|
| `remotePath` | Text | Yes | - | Path to remote directory to list |
| `recursive` | Checkbox | No | `false` | Include subdirectories in listing |
| `fileTypeFilter` | Select | No | `All` | Filter by type: `All`, `Files`, or `Directories` |

### Filtering Parameters

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------|
| `filterPattern` | Text | No | - | Glob pattern to filter by filename (e.g., `*.csv`) |
| `modifiedAfter` | Text | No | - | Only include files modified after this date/time |
| `modifiedBefore` | Text | No | - | Only include files modified before this date/time |
| `minFileSize` | Number | No | `-1` | Minimum file size in bytes (-1 to disable) |
| `maxFileSize` | Number | No | `-1` | Maximum file size in bytes (-1 to disable) |

### Sorting Parameters

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------|
| `sortBy` | Select | No | `Name` | Sort by: `Name`, `Size`, `Date`, or `Type` |
| `sortOrder` | Select | No | `Ascending` | Sort direction: `Ascending` or `Descending` |

### Output Parameters

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------|
| `saveToFile` | Checkbox | No | `false` | Save file list to a file for downstream use |
| `outputFileFormat` | Select | No | `JSON` | Output format: `JSON` or `CSV` |
| `outputFileName` | Text | No | `ftp_list_output` | Name of output file (extension added automatically) |

## Output Data Structure

The plugin outputs structured data in the following JSON format:

```json
{
  "tool": "ftpList",
  "success": true,
  "protocol": "sftp",
  "host": "example.com",
  "remotePath": "/data/",
  "totalFiles": 10,
  "totalDirectories": 3,
  "totalSize": 12450000,
  "items": [
    {
      "name": "report.csv",
      "path": "/data/report.csv",
      "type": "file",
      "size": 1024000,
      "modified": "2026-02-21T10:00:00Z",
      "permissions": "-rw-r--r--"
    },
    {
      "name": "archive",
      "path": "/data/archive",
      "type": "directory",
      "size": 0,
      "modified": "2026-02-20T15:30:00Z",
      "permissions": "drwxr-xr-x"
    }
  ],
  "treeView": "/data/\n├── report.csv (1024000 bytes)\n└── archive/",
  "timestamp": "2026-02-21T14:30:00Z",
  "outputFile": "/path/to/ftp_list_output.json"
}
```

### Output Fields

| Field | Type | Description |
|-------|------|-------------|
| `tool` | String | Always `"ftpList"` |
| `success` | Boolean | `true` if operation succeeded, `false` if failed |
| `protocol` | String | Protocol used: `ftp`, `ftps`, or `sftp` |
| `host` | String | Server hostname |
| `remotePath` | String | Remote directory path that was listed |
| `totalFiles` | Number | Count of files found (after filtering) |
| `totalDirectories` | Number | Count of directories found (after filtering) |
| `totalSize` | Number | Total size of all files in bytes |
| `items` | Array | List of file/directory objects |
| `treeView` | String | ASCII tree visualization of directory structure |
| `timestamp` | String | ISO 8601 timestamp of operation |
| `outputFile` | String | Path to saved output file (if `saveToFile` enabled) |

### Item Object Structure

| Field | Type | Description |
|-------|------|-------------|
| `name` | String | Filename or directory name |
| `path` | String | Full remote path |
| `type` | String | `"file"` or `"directory"` |
| `size` | Number | File size in bytes (0 for directories) |
| `modified` | String | ISO 8601 modification timestamp |
|| `permissions` | String | File permissions (Unix-style or octal) |

---

## Functions Reference

For detailed documentation of all functions used in this plugin (including protocol-specific functions, helpers, and visualization tools), see **[FUNCTIONS.md](FUNCTIONS.md)**.

Key functions include:
- `Get-FTPFileList` - Lists files from FTP/FTPS servers
- `Get-SFTPFileList` - Lists files from SFTP servers
- `Get-TreeView` - Generates ASCII tree visualization
- `Format-FileSize` - Converts bytes to human-readable format
- `Invoke-FTPList` - Main orchestrator function

---

## Examples

### Example 1: List All Files in Directory (Non-Recursive)

Simple listing of all files and directories in a single directory.

**Configuration:**
```json
{
  "protocol": "ftp",
  "host": "ftp.example.com",
  "username": "user",
  "password": "pass",
  "remotePath": "/data"
}
```

**Result:**
- Lists all items in `/data`
- Does not traverse subdirectories
- Displays ASCII tree in job output
- Returns sorted list (by name, ascending)

---

### Example 2: Recursive Listing with CSV Export

List all files recursively and save results to CSV file for archival or downstream processing.

**Configuration:**
```json
{
  "protocol": "sftp",
  "host": "sftp.example.com",
  "port": 22,
  "username": "admin",
  "password": "secure123",
  "remotePath": "/var/www/html",
  "recursive": true,
  "saveToFile": true,
  "outputFileFormat": "CSV",
  "outputFileName": "website_files_inventory"
}
```

**Result:**
- Lists all files recursively from `/var/www/html`
- Saves complete file list to `website_files_inventory.csv`
- CSV includes: name, path, type, size, modified date, permissions
- File is declared as artifact for downstream workflow steps

---

### Example 3: Filter by Pattern and Date Range

List only CSV files that were modified within a specific date range.

**Configuration:**
```json
{
  "protocol": "ftps",
  "host": "secure-ftp.example.com",
  "ftpsMode": "Explicit",
  "username": "reports",
  "password": "pass123",
  "remotePath": "/reports/2026",
  "recursive": true,
  "fileTypeFilter": "Files",
  "filterPattern": "*.csv",
  "modifiedAfter": "2026-02-01T00:00:00",
  "modifiedBefore": "2026-02-28T23:59:59",
  "sortBy": "Date",
  "sortOrder": "Descending"
}
```

**Result:**
- Lists only CSV files (no directories)
- Only includes files modified in February 2026
- Sorted by modification date (newest first)
- Perfect for finding recent reports

---

### Example 4: List Large Files Sorted by Size

Find all files larger than 1MB and sort by size to identify largest files.

**Configuration:**
```json
{
  "protocol": "sftp",
  "host": "storage.example.com",
  "username": "admin",
  "sshKeyPath": "/home/user/.ssh/id_rsa",
  "remotePath": "/backups",
  "recursive": true,
  "fileTypeFilter": "Files",
  "minFileSize": 1048576,
  "sortBy": "Size",
  "sortOrder": "Descending"
}
```

**Result:**
- Lists only files (excludes directories)
- Only includes files ≥ 1MB (1,048,576 bytes)
- Sorted by size (largest first)
- Useful for storage analysis and cleanup planning

---

### Example 5: Directory Listing for Workflow Chaining

List files and pass results to FTP Download plugin for selective downloading.

**Workflow:**
1. **FTP List Plugin** - List all log files from past 7 days
2. **FTP Download Plugin** - Download files from the list

**FTP List Configuration:**
```json
{
  "protocol": "ftp",
  "host": "logs.example.com",
  "username": "logger",
  "password": "logpass",
  "remotePath": "/logs",
  "recursive": false,
  "fileTypeFilter": "Files",
  "filterPattern": "app_*.log",
  "modifiedAfter": "2026-02-14T00:00:00",
  "sortBy": "Name",
  "sortOrder": "Ascending",
  "saveToFile": true,
  "outputFileFormat": "JSON",
  "outputFileName": "logs_to_download"
}
```

**FTP Download Configuration (Next Step):**
```json
{
  "protocol": "ftp",
  "host": "logs.example.com",
  "username": "logger",
  "password": "logpass",
  "downloadMode": "singleFile",
  "remoteFile": "{{item.path}}",
  "localDestination": "/local/logs",
  "deleteAfterDownload": false
}
```

**Usage:**
- FTP List outputs `logs_to_download.json` containing file paths
- Use workflow logic or scripting to iterate over `items` array
- For each item, trigger FTP Download with `remoteFile` = `item.path`
- Alternative: use pattern matching in Download plugin if listing is for validation only

---

### Example 6: SFTP with SSH Key Authentication

List files from SFTP server using private key authentication.

**Configuration:**
```json
{
  "protocol": "sftp",
  "host": "secure.example.com",
  "port": 2222,
  "username": "deploy",
  "sshKeyPath": "/secure/keys/deploy_rsa",
  "sshKeyPassphrase": "key_password",
  "remotePath": "/deployments/production",
  "recursive": true,
  "fileTypeFilter": "Files",
  "filterPattern": "*.tar.gz",
  "sortBy": "Date",
  "sortOrder": "Descending"
}
```

**Result:**
- Connects via SFTP using SSH key authentication
- Lists all `.tar.gz` deployment archives
- Sorted by date (newest first)
- Useful for deployment verification and rollback planning

---

## ASCII Tree Visualization

The plugin generates a beautiful ASCII tree visualization that is displayed in the job output. This provides an intuitive view of the directory structure.

**Example Tree Output:**
```
/data/
├── reports/
│   ├── 2026-01-report.csv (524288 bytes)
│   ├── 2026-02-report.csv (612352 bytes)
│   └── archive/
│       ├── 2025-12-report.csv (498176 bytes)
│       └── 2025-11-report.csv (486912 bytes)
├── logs/
│   ├── app.log (102400 bytes)
│   └── error.log (8192 bytes)
└── README.txt (2048 bytes)
```

**Features:**
- Shows directory hierarchy with proper indentation
- Displays file sizes for files
- Indicates directories with trailing `/`
- Uses Unicode box-drawing characters for clean appearance

## Common Use Cases

### 1. File Existence Check
Verify specific files exist before downloading or processing.

```json
{
  "remotePath": "/incoming",
  "filterPattern": "daily_report_*.csv",
  "modifiedAfter": "2026-02-21T00:00:00"
}
```

### 2. Storage Audit
Generate inventory of all files for storage analysis.

```json
{
  "remotePath": "/",
  "recursive": true,
  "saveToFile": true,
  "outputFileFormat": "CSV",
  "outputFileName": "storage_audit_2026"
}
```

### 3. New File Detection
Find files created or modified since last workflow run.

```json
{
  "remotePath": "/dropbox",
  "modifiedAfter": "{{workflow.lastRunTime}}",
  "saveToFile": true
}
```

### 4. Large File Identification
Identify files exceeding size threshold for cleanup.

```json
{
  "remotePath": "/temp",
  "recursive": true,
  "minFileSize": 104857600,
  "sortBy": "Size",
  "sortOrder": "Descending"
}
```

### 5. Directory Structure Documentation
Generate documentation of FTP directory structure.

```json
{
  "remotePath": "/",
  "recursive": true,
  "saveToFile": true,
  "outputFileFormat": "JSON",
  "outputFileName": "ftp_structure_documentation"
}
```

## Error Handling

The plugin handles errors gracefully and returns detailed error information:

```json
{
  "tool": "ftpList",
  "success": false,
  "error": "Connection refused",
  "details": "Failed to connect to ftp.example.com:21",
  "timestamp": "2026-02-21T14:30:00Z"
}
```

### Common Errors

| Error | Cause | Solution |
|-------|-------|----------|
| Connection refused | Server not reachable or wrong port | Verify host, port, and firewall settings |
| Authentication failed | Invalid credentials | Check username and password |
| Path not found | Remote path doesn't exist | Verify remote path exists on server |
| Permission denied | Insufficient permissions | Check user permissions on server |
| Module not found | Posh-SSH not installed (SFTP) | Plugin will auto-install; ensure internet access |

## Performance Considerations

### Recursive Listing
- Recursive listings on large directory trees may take time
- Consider non-recursive listing for large file systems
- Use filters to reduce result set size

### Pattern Matching
- Pattern filters are applied after retrieval, not server-side
- For large directories, consider server-side filtering if available
- Use file type filter to reduce processing overhead

### Output File Size
- Large result sets can produce large JSON/CSV files
- Consider filtering to reduce output size
- Use CSV format for better compression and smaller file size

---

## Dependencies

| Dependency | Required For | Installation |
|------------|-------------|--------------|
| [PowerShell 7.0+](https://github.com/PowerShell/PowerShell) | All protocols | Manual (pre-requisite) |
| [Posh-SSH](https://github.com/darkoperator/Posh-SSH) (v3.2.7+) | SFTP only | **Auto-installed** on first SFTP use |
| .NET `System.Net.FtpWebRequest` | FTP / FTPS Explicit | Built-in (part of .NET runtime) |
| .NET `System.Net.Sockets.TcpClient` | FTPS Implicit | Built-in (part of .NET runtime) |

**Posh-SSH auto-installation:** When you first run an SFTP list operation, the plugin checks if `Posh-SSH` is installed. If not, it automatically runs `Install-Module -Name Posh-SSH -Scope CurrentUser -Force`. This is a one-time operation. Subsequent runs skip the installation check.

---

## Testing Locally

You can test the plugin locally by piping a JSON job object to the script:

```bash
pwsh -NoProfile -ExecutionPolicy Bypass -File ./ftp.ps1 < job.json
```

**Example `job.json` for basic listing:**
```json
{
  "params": {
    "protocol": "ftp",
    "host": "ftp.example.com",
    "username": "testuser",
    "password": "testpass",
    "remotePath": "/data"
  }
}
```

**Example `job.json` for recursive listing with filters:**
```json
{
  "params": {
    "protocol": "sftp",
    "host": "sftp.example.com",
    "username": "admin",
    "password": "secure123",
    "remotePath": "/reports",
    "recursive": true,
    "fileTypeFilter": "Files",
    "filterPattern": "*.csv",
    "sortBy": "Date",
    "sortOrder": "Descending"
  }
}
```

**Example `job.json` for listing with file export:**
```json
{
  "params": {
    "protocol": "sftp",
    "host": "storage.example.com",
    "username": "admin",
    "sshKeyPath": "/home/user/.ssh/id_rsa",
    "remotePath": "/backups",
    "recursive": true,
    "minFileSize": 1048576,
    "sortBy": "Size",
    "sortOrder": "Descending",
    "saveToFile": true,
    "outputFileFormat": "CSV",
    "outputFileName": "large_files_inventory"
  }
}
```

---

## License

This project is licensed under the MIT License. See the [LICENSE.md](LICENSE.md) file for details.

---

## Author

**Tim Alderweireldt**
- Plugin: xyOps FTP List
- Year: 2026

---

## Version History

### v1.0.0 (2026-02-21)
- Initial release
- **3 protocols:** FTP (plain), FTPS (Explicit + Implicit TLS), SFTP (SSH)
- **Recursive listing** with subdirectory traversal
- **Advanced filtering:** Pattern matching (glob), date range, size range, file type
- **Sorting options:** Sort by name, size, date, or type (ascending/descending)
- **ASCII tree visualization** with human-readable file sizes
- **Export formats:** Save results to JSON or CSV
- **22 configurable parameters** for complete control
- **6 secrets** in xyOps Secret Vault with parameter override
- Posh-SSH auto-installation for SFTP
- File metadata: name, path, size, modified date, permissions, type
- Generated files declared as output for downstream workflow steps
- Comprehensive error handling
- Structured output data for downstream job chaining
- Cross-platform: Linux, Windows, macOS

---

**Need help?** Open an issue on GitHub or contact the author.
