const std = @import("std");
const windows = std.os.windows;

pub extern "kernel32" fn CreateDirectoryW(
    lpPathName: [*:0]const u16,
    lpSecurityAttributes: ?*windows.SECURITY_ATTRIBUTES,
) callconv(.winapi) windows.BOOL;

pub extern "kernel32" fn CreateFileW(
    lpFileName: [*:0]const u16,
    dwDesiredAccess: windows.DWORD,
    dwShareMode: windows.DWORD,
    lpSecurityAttributes: ?*windows.SECURITY_ATTRIBUTES,
    dwCreationDisposition: windows.DWORD,
    dwFlagsAndAttributes: windows.DWORD,
    hTemplateFile: ?windows.HWND,
) callconv(.winapi) windows.HANDLE;

pub extern "kernel32" fn CreateHardLinkW(
    lpFileName: [*:0]const u16,
    lpExistingFileName: [*:0]const u16,
    lpSecurityAttributes: ?*windows.SECURITY_ATTRIBUTES,
) callconv(.winapi) windows.BOOL;

pub extern "kernel32" fn DeviceIoControl(
    hDevice: windows.HANDLE,
    dwIoControlCode: windows.DWORD,
    lpInBuffer: ?*const anyopaque,
    nInBufferSize: windows.DWORD,
    lpOutBuffer: ?*anyopaque,
    nOutBufferSize: windows.DWORD,
    lpBytesReturned: ?*windows.DWORD,
    lpOverlapped: ?*OVERLAPPED,
) callconv(.winapi) windows.BOOL;

const MountPointReparseHeader = extern struct {
    ReparseTag: windows.DWORD,
    ReparseDataLength: u16,
    Reserved: u16,
    SubstituteNameOffset: u16,
    SubstituteNameLength: u16,
    PrintNameOffset: u16,
    PrintNameLength: u16,
};

const OVERLAPPED = extern struct {
    Internal: usize,
    InternalHigh: usize,
    DUMMYUNIONNAME: extern union {
        DUMMYSTRUCTNAME: extern struct {
            Offset: u32,
            OffsetHigh: u32,
        },
        Pointer: ?*anyopaque,
    },
    hEvent: ?windows.HANDLE,
};

const GENERIC_WRITE = 0x40000000;
const OPEN_EXISTING = 3;
const FILE_FLAG_BACKUP_SEMANTICS = 0x02000000;
const FILE_FLAG_OPEN_REPARSE_POINT = 0x00200000;
const FSCTL_SET_REPARSE_POINT = 0x000900A4;
const IO_REPARSE_TAG_MOUNT_POINT = 0xA0000003;

pub fn createJunction(
    allocator: std.mem.Allocator,
    io: std.Io,
    junction_path: []const u8,
    target_path: []const u8,
) !void {
    // Resolve target_path to an absolute path (Windows junctions require full paths)
    const abs_target = try std.Io.Dir.cwd().realPathFileAlloc(io, target_path, allocator);
    defer allocator.free(abs_target);

    // Junctions require the NT namespace prefix "\??\"
    const nt_target = try std.fmt.allocPrint(allocator, "\\??\\{s}", .{abs_target});
    defer allocator.free(nt_target);

    const junction_w = try std.unicode.utf8ToUtf16LeAllocZ(allocator, junction_path);
    defer allocator.free(junction_w);

    const nt_target_w = try std.unicode.utf8ToUtf16LeAllocZ(allocator, nt_target);
    defer allocator.free(nt_target_w);

    const print_name_w = try std.unicode.utf8ToUtf16LeAllocZ(allocator, abs_target);
    defer allocator.free(print_name_w);

    // Step 1: Create the empty directory that will become the junction
    if (CreateDirectoryW(junction_w.ptr, null) == windows.BOOL.FALSE) {
        return error.CreateDirectoryFailed;
    }

    // Step 2: Open a handle to the directory
    const handle = CreateFileW(
        junction_w.ptr,
        GENERIC_WRITE,
        0,
        null,
        OPEN_EXISTING,
        FILE_FLAG_BACKUP_SEMANTICS | FILE_FLAG_OPEN_REPARSE_POINT,
        null,
    );
    if (handle == windows.INVALID_HANDLE_VALUE) {
        return error.OpenDirectoryFailed;
    }
    defer windows.CloseHandle(handle);

    // Step 3: Build the REPARSE_DATA_BUFFER payload
    const sub_bytes: u16 = @intCast(nt_target_w.len * 2);
    const print_bytes: u16 = @intCast(print_name_w.len * 2);
    // Data length after the 8-byte common header: 8-byte mount header + both strings + 2 null terminators
    const reparse_data_len: u16 = 8 + sub_bytes + 2 + print_bytes + 2;
    const total_buf_size: usize = 8 + reparse_data_len;

    const buf = try allocator.alignedAlloc(u8, .fromByteUnits(@alignOf(MountPointReparseHeader)), total_buf_size);
    defer allocator.free(buf);
    @memset(buf, 0);

    const header: *MountPointReparseHeader = @ptrCast(buf.ptr);
    header.* = .{
        .ReparseTag = IO_REPARSE_TAG_MOUNT_POINT,
        .ReparseDataLength = reparse_data_len,
        .Reserved = 0,
        .SubstituteNameOffset = 0,
        .SubstituteNameLength = sub_bytes,
        .PrintNameOffset = sub_bytes + 2, // Right after SubstituteName + its null terminator
        .PrintNameLength = print_bytes,
    };

    // Copy UTF-16 bytes into PathBuffer right after the 16-byte header
    const path_buf = buf[16..];
    @memcpy(path_buf[0..sub_bytes], std.mem.sliceAsBytes(nt_target_w[0..nt_target_w.len]));
    const print_start = sub_bytes + 2;
    @memcpy(path_buf[print_start .. print_start + print_bytes], std.mem.sliceAsBytes(print_name_w[0..print_name_w.len]));

    // Step 4: Apply the reparse point via DeviceIoControl
    var bytes_returned: windows.DWORD = 0;
    const ok = DeviceIoControl(
        handle,
        FSCTL_SET_REPARSE_POINT,
        buf.ptr,
        @intCast(total_buf_size),
        null,
        0,
        &bytes_returned,
        null,
    );

    if (ok == windows.BOOL.FALSE) {
        std.debug.print("DeviceIoControl failed: {}\n", .{windows.GetLastError()});
        return error.SetReparsePointFailed;
    }
}

pub fn createHardLink(
    allocator: std.mem.Allocator,
    hardlink_path: []const u8,
    target_path: []const u8,
) !void {
    const hardlink_w = try std.unicode.utf8ToUtf16LeAllocZ(allocator, hardlink_path);
    defer allocator.free(hardlink_w);

    const target_w = try std.unicode.utf8ToUtf16LeAllocZ(allocator, target_path);
    defer allocator.free(target_w);

    const ok = CreateHardLinkW(hardlink_w.ptr, target_w.ptr, null);

    if (ok == windows.BOOL.FALSE) {
        std.debug.print("DeviceIoControl failed: {}\n", .{windows.GetLastError()});
        return error.SetHardLinkFailed;
    }
}
