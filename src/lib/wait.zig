const std = @import("std");
const windows = std.os.windows;

const CTRL_C_EVENT: windows.DWORD = 0;
const CTRL_BREAK_EVENT: windows.DWORD = 1;
const CTRL_CLOSE_EVENT: windows.DWORD = 2;

const PHANDLER_ROUTINE = *const fn (dwCtrlType: windows.DWORD) callconv(.winapi) windows.BOOL;

extern "kernel32" fn SetConsoleCtrlHandler(
    HandlerRoutine: ?PHANDLER_ROUTINE,
    Add: windows.BOOL,
) callconv(.winapi) windows.BOOL;

var shutdown_event: std.Io.Event = .unset;
var global_io: std.Io = undefined;

fn ctrlHandler(dwCtrlType: windows.DWORD) callconv(.winapi) windows.BOOL {
    switch (dwCtrlType) {
        CTRL_C_EVENT, CTRL_BREAK_EVENT, CTRL_CLOSE_EVENT => {
            shutdown_event.set(global_io);
            return windows.BOOL.TRUE; // Prevents Windows from immediately killing the process
        },
        else => return windows.BOOL.FALSE,
    }
}

pub fn wait(io: std.Io) !void {
    global_io = io;

    if (SetConsoleCtrlHandler(ctrlHandler, windows.BOOL.TRUE) == windows.BOOL.FALSE) {
        return error.SetConsoleCtrlHandlerFailed;
    }
    defer _ = SetConsoleCtrlHandler(ctrlHandler, windows.BOOL.FALSE);

    std.debug.print("Running until Ctrl-C...\n", .{});

    try shutdown_event.wait(io);

    std.debug.print("\nCtrl-C, cleaning up and exiting.\n", .{});
}
