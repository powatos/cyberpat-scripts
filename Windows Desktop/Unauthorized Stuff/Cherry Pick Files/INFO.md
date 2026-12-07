# Cherry Pick Files

## Launch
If executable doesn't launch properly, recompile with *-std=c++23* and *-lstdc++fs*
Launch executable with first argument being the directory to start cherry picking
Cherry picking is recursive through subdirectories

## Cherry pick
Enter 'A' to keep file
Enter 'D' to delete file (files aren't deleted until the end)

## Modify
Enter a number to remove it from the deletion list
Enter '0' to proceed to deletion

*Note: deletion may not succeed on every file; errors will be displayed*

## Folder cleanup
Empty folders are automatically deleted at the end