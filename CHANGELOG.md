# Changelog

All notable changes to the xyOps FTP List Plugin will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-02-21

### Added
- Initial release of FTP List Plugin
- Support for FTP, FTPS (Explicit/Implicit), and SFTP protocols
- Recursive directory listing capability
- Comprehensive file metadata retrieval (name, size, modification date, type, permissions, path)
- File type filtering (All, Files Only, Directories Only)
- Glob pattern matching for filename filtering
- Date range filtering (modified after/before)
- File size range filtering (minimum/maximum)
- Sorting by name, size, date, or type (ascending/descending)
- ASCII tree visualization of directory structure
- Export to JSON or CSV file formats
- Auto-installation of Posh-SSH module for SFTP
- Support for SSH key-based authentication (SFTP)
- Support for passive mode (FTP/FTPS)
- Detailed error handling and reporting
- Comprehensive logging with colored output
- 22 configurable parameters for maximum flexibility
- Structured JSON output for workflow integration
- Output file declaration for downstream workflow steps
- Comprehensive documentation with 6 detailed examples
- Performance optimizations for large directory listings
- Compatible with PowerShell 5.1+

### Features by Category

#### Protocol Support
- FTP with passive/active mode
- FTPS Explicit mode with TLS encryption
- FTPS Implicit mode with WinSCP integration
- SFTP with password authentication
- SFTP with SSH key authentication (with optional passphrase)

#### Listing Features
- Non-recursive (single directory) listing
- Recursive (multi-level) directory traversal
- Automatic default port detection (FTP=21, FTPS Explicit=21, FTPS Implicit=990, SFTP=22)
- Anonymous FTP support
- Unix-style permission parsing
- Multiple date format handling

#### Filtering Capabilities
- File type filter: all items, files only, or directories only
- Glob pattern matching (e.g., *.csv, report_*.txt)
- Modified after date filter (ISO 8601 or parseable date strings)
- Modified before date filter
- Minimum file size filter (bytes)
- Maximum file size filter (bytes)
- Automatic directory exclusion from size filters

#### Sorting Options
- Sort by name (alphabetical)
- Sort by size (numeric)
- Sort by modification date (chronological)
- Sort by type (file/directory)
- Ascending or descending order

#### Output Features
- Structured JSON data output with complete metadata
- ASCII tree visualization displayed in job output
- Optional export to JSON file
- Optional export to CSV file
- Automatic file extension handling
- File declaration for downstream workflow integration
- Statistics: total files, total directories, total size
- ISO 8601 timestamp formatting

#### Error Handling
- Graceful error handling with detailed messages
- Connection error reporting
- Authentication failure detection
- Path validation
- Permission error handling
- Module dependency checking

### Technical Details
- **Script Size**: 910 lines
- **Parameters**: 22 configurable options
- **Functions**: 11 helper functions
- **Supported Protocols**: FTP, FTPS (Explicit/Implicit), SFTP
- **Output Formats**: JSON (structured data), CSV (tabular data), ASCII tree (visual)
- **Dependencies**: Posh-SSH (SFTP, auto-installed), WinSCPnet.dll (FTPS Implicit, manual)
- **PowerShell Version**: 5.1+
- **Exit Codes**: 0 (success), 1 (error)

### Use Cases
- File existence verification before downloading
- Storage auditing and inventory generation
- New file detection for automated workflows
- Large file identification for cleanup operations
- Directory structure documentation
- Pre-download validation and file selection
- Integration with FTP Download plugin for workflow chaining
- Deployment verification and rollback planning
- Log file monitoring and collection
- Report generation and archival

### Documentation
- Comprehensive README.md with feature descriptions
- 6 detailed usage examples with configurations
- Parameter reference tables
- Output data structure documentation
- ASCII tree visualization examples
- Common use case scenarios
- Error handling guide
- Performance considerations
- Related plugins information

### Known Limitations
- Explicit FTPS mode uses simplified TLS handling (production deployment may require enhancements)
- Pattern filtering is client-side (not server-side)
- Large recursive listings may be time-consuming
- WinSCPnet.dll must be manually installed for FTPS Implicit mode

### Future Enhancements (Planned)
- Server-side pattern filtering where supported
- Progress reporting for large directory listings
- Parallel listing for multiple directories
- Caching mechanism for repeated listings
- Enhanced FTPS Explicit TLS certificate validation
- Bandwidth throttling options
- Compression support for output files
- XML output format
- Custom column selection for CSV export
- Regex pattern support in addition to glob

---

## Version History Summary

| Version | Date | Description |
|---------|------|-------------|
| 1.0.0 | 2026-02-21 | Initial release with full feature set |

---

For detailed information about features and usage, see [README.md](README.md).
