section '.idata' import data readable writeable

    dd 0, 0, 0, RVA kernel32_name, RVA kernel32_table
    dd 0, 0, 0, RVA user32_name, RVA user32_table
    dd 0, 0, 0, 0, 0

kernel32_table:
    imp_ExitProcess                dq RVA _ExitProcess
    imp_GetStdHandle               dq RVA _GetStdHandle
    imp_WriteFile                  dq RVA _WriteFile
    imp_ReadFile                   dq RVA _ReadFile
    imp_CreateFileW                dq RVA _CreateFileW
    imp_DeleteFileW                dq RVA _DeleteFileW
    imp_MoveFileExW                dq RVA _MoveFileExW
    imp_CloseHandle                dq RVA _CloseHandle
    imp_GetFileSizeEx              dq RVA _GetFileSizeEx
    imp_VirtualAlloc               dq RVA _VirtualAlloc
    imp_VirtualFree                dq RVA _VirtualFree
    imp_GlobalAlloc                dq RVA _GlobalAlloc
    imp_GlobalLock                 dq RVA _GlobalLock
    imp_GlobalUnlock               dq RVA _GlobalUnlock
    imp_GlobalFree                 dq RVA _GlobalFree
    imp_GlobalSize                 dq RVA _GlobalSize
    imp_GetFullPathNameW           dq RVA _GetFullPathNameW
    imp_GetConsoleMode             dq RVA _GetConsoleMode
    imp_SetConsoleMode             dq RVA _SetConsoleMode
    imp_GetConsoleScreenBufferInfo dq RVA _GetConsoleScreenBufferInfo
    imp_SetConsoleScreenBufferSize dq RVA _SetConsoleScreenBufferSize
    imp_GetConsoleCursorInfo       dq RVA _GetConsoleCursorInfo
    imp_SetConsoleCursorInfo       dq RVA _SetConsoleCursorInfo
    imp_ReadConsoleInputW          dq RVA _ReadConsoleInputW
    imp_PeekConsoleInputW          dq RVA _PeekConsoleInputW
    imp_CreateEventW               dq RVA _CreateEventW
    imp_SetEvent                   dq RVA _SetEvent
    imp_CreateThread               dq RVA _CreateThread
    imp_Sleep                      dq RVA _Sleep
    imp_WaitForSingleObject        dq RVA _WaitForSingleObject
    imp_WaitForMultipleObjects     dq RVA _WaitForMultipleObjects
    imp_GetConsoleOutputCP         dq RVA _GetConsoleOutputCP
    imp_SetConsoleOutputCP         dq RVA _SetConsoleOutputCP
    imp_GetConsoleWindow           dq RVA _GetConsoleWindow
    imp_GetCommandLineW            dq RVA _GetCommandLineW
    imp_GetModuleFileNameW         dq RVA _GetModuleFileNameW
    imp_GetFileType                dq RVA _GetFileType
    imp_GetTempPathW               dq RVA _GetTempPathW
    imp_GetEnvironmentVariableW    dq RVA _GetEnvironmentVariableW
    imp_CreateDirectoryW           dq RVA _CreateDirectoryW
    imp_FindFirstFileW             dq RVA _FindFirstFileW
    imp_FindNextFileW              dq RVA _FindNextFileW
    imp_FindClose                  dq RVA _FindClose
    imp_QueryPerformanceCounter    dq RVA _QueryPerformanceCounter
    imp_QueryPerformanceFrequency  dq RVA _QueryPerformanceFrequency
    imp_GetCurrentProcessId        dq RVA _GetCurrentProcessId
    imp_CancelSynchronousIo        dq RVA _CancelSynchronousIo
    imp_FlushFileBuffers           dq RVA _FlushFileBuffers
    dq 0

user32_table:
    imp_GetWindowLongW             dq RVA _GetWindowLongW
    imp_SetWindowLongW             dq RVA _SetWindowLongW
    imp_GetLayeredWindowAttributes dq RVA _GetLayeredWindowAttributes
    imp_SetLayeredWindowAttributes dq RVA _SetLayeredWindowAttributes
    imp_OpenClipboard              dq RVA _OpenClipboard
    imp_EmptyClipboard             dq RVA _EmptyClipboard
    imp_GetClipboardData           dq RVA _GetClipboardData
    imp_SetClipboardData           dq RVA _SetClipboardData
    imp_CloseClipboard             dq RVA _CloseClipboard
    dq 0

kernel32_name db 'KERNEL32.DLL', 0
user32_name   db 'USER32.DLL', 0

align 2
_ExitProcess                dw 0
                            db 'ExitProcess', 0
align 2
_GetStdHandle               dw 0
                            db 'GetStdHandle', 0
align 2
_WriteFile                  dw 0
                            db 'WriteFile', 0
align 2
_ReadFile                   dw 0
                            db 'ReadFile', 0
align 2
_CreateFileW                dw 0
                            db 'CreateFileW', 0
align 2
_DeleteFileW                dw 0
                            db 'DeleteFileW', 0
align 2
_MoveFileExW                dw 0
                            db 'MoveFileExW', 0
align 2
_CloseHandle                dw 0
                            db 'CloseHandle', 0
align 2
_GetFileSizeEx              dw 0
                            db 'GetFileSizeEx', 0
align 2
_VirtualAlloc               dw 0
                            db 'VirtualAlloc', 0
align 2
_VirtualFree                dw 0
                            db 'VirtualFree', 0
align 2
_GlobalAlloc                dw 0
                            db 'GlobalAlloc', 0
align 2
_GlobalLock                 dw 0
                            db 'GlobalLock', 0
align 2
_GlobalUnlock               dw 0
                            db 'GlobalUnlock', 0
align 2
_GlobalFree                 dw 0
                            db 'GlobalFree', 0
align 2
_GlobalSize                 dw 0
                            db 'GlobalSize', 0
align 2
_GetFullPathNameW           dw 0
                            db 'GetFullPathNameW', 0
align 2
_GetConsoleMode             dw 0
                            db 'GetConsoleMode', 0
align 2
_SetConsoleMode             dw 0
                            db 'SetConsoleMode', 0
align 2
_GetConsoleScreenBufferInfo dw 0
                            db 'GetConsoleScreenBufferInfo', 0
align 2
_SetConsoleScreenBufferSize dw 0
                            db 'SetConsoleScreenBufferSize', 0
align 2
_GetConsoleCursorInfo       dw 0
                            db 'GetConsoleCursorInfo', 0
align 2
_SetConsoleCursorInfo       dw 0
                            db 'SetConsoleCursorInfo', 0
align 2
_ReadConsoleInputW          dw 0
                            db 'ReadConsoleInputW', 0
align 2
_PeekConsoleInputW          dw 0
                            db 'PeekConsoleInputW', 0
align 2
_CreateEventW               dw 0
                            db 'CreateEventW', 0
align 2
_SetEvent                   dw 0
                            db 'SetEvent', 0
align 2
_CreateThread               dw 0
                            db 'CreateThread', 0
align 2
_Sleep                      dw 0
                            db 'Sleep', 0
align 2
_WaitForSingleObject        dw 0
                            db 'WaitForSingleObject', 0
align 2
_WaitForMultipleObjects     dw 0
                            db 'WaitForMultipleObjects', 0
align 2
_GetConsoleOutputCP         dw 0
                            db 'GetConsoleOutputCP', 0
align 2
_SetConsoleOutputCP         dw 0
                            db 'SetConsoleOutputCP', 0
align 2
_GetConsoleWindow           dw 0
                            db 'GetConsoleWindow', 0
align 2
_GetCommandLineW            dw 0
                            db 'GetCommandLineW', 0
align 2
_GetModuleFileNameW         dw 0
                            db 'GetModuleFileNameW', 0
align 2
_GetFileType                dw 0
                            db 'GetFileType', 0
align 2
_GetTempPathW               dw 0
                            db 'GetTempPathW', 0
align 2
_GetEnvironmentVariableW    dw 0
                            db 'GetEnvironmentVariableW', 0
align 2
_CreateDirectoryW           dw 0
                            db 'CreateDirectoryW', 0
align 2
_FindFirstFileW             dw 0
                            db 'FindFirstFileW', 0
align 2
_FindNextFileW              dw 0
                            db 'FindNextFileW', 0
align 2
_FindClose                  dw 0
                            db 'FindClose', 0
align 2
_QueryPerformanceCounter    dw 0
                            db 'QueryPerformanceCounter', 0
align 2
_QueryPerformanceFrequency  dw 0
                            db 'QueryPerformanceFrequency', 0
align 2
_GetCurrentProcessId        dw 0
                            db 'GetCurrentProcessId', 0
align 2
_CancelSynchronousIo        dw 0
                            db 'CancelSynchronousIo', 0
align 2
_FlushFileBuffers           dw 0
                            db 'FlushFileBuffers', 0
align 2
_GetWindowLongW             dw 0
                            db 'GetWindowLongW', 0
align 2
_SetWindowLongW             dw 0
                            db 'SetWindowLongW', 0
align 2
_GetLayeredWindowAttributes dw 0
                            db 'GetLayeredWindowAttributes', 0
align 2
_SetLayeredWindowAttributes dw 0
                            db 'SetLayeredWindowAttributes', 0
align 2
_OpenClipboard              dw 0
                            db 'OpenClipboard', 0
align 2
_EmptyClipboard             dw 0
                            db 'EmptyClipboard', 0
align 2
_GetClipboardData           dw 0
                            db 'GetClipboardData', 0
align 2
_SetClipboardData           dw 0
                            db 'SetClipboardData', 0
align 2
_CloseClipboard             dw 0
                            db 'CloseClipboard', 0
