# TURBO GORILLAS

A rough and naive recreation of the classic GORILLAS.BAS (from QBasic) in Turbo Pascal.

Originally written in Turbo Pascal 7 for MSDOS, but later ported to Free Pascal Compiler and Win32.

# HOW TO RUN

You REALLY shouldn't trust random executeables from the internet, but I have included a Windows build for those that don't want to go through the hassle of building from source.

Just download GORILLA.exe and run from Windows (should work in Win32 and Win64).

# HOW TO BUILD

You will need Free Pascal Compiler:
https://www.freepascal.org/

You will need to use the -MTP flag when building to enable Turbo Pascal compatibility.

If you are building for Windows you will also need to use the -Twin32 flag.

To be frank, at the time of preserving this project, Win32 mode is the only one I know works for sure.

# KNOWN ISSUES

- If you force close the game window, the process may hang and you will have to kill it using task manager.
- If a banana hits close to a gorrilla, there roof of the gorrilla's building might redraw over the crater.

# COPYRIGHT / LICENSE

Creative Commons Attribution-ShareAlike 3.0 Australia (CC BY-SA 3.0 AU)

With due credit to the original authors of the QBasic version at Microsoft.