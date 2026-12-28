# LiveContainer + SideStore with the Apple sign-in fix

Temporary build that fixes sign-in error -20970 until SideStore ships its own fix.
It fetches LiveContainer and SideStore at fixed versions, applies `patches/`, and builds on a GitHub Mac.

Run it: Actions > "Build LiveContainer with the sign-in fix" > Run workflow.
Result: artifact `LiveContainer-SideStore-fixed`.

Only SideStore: Actions > "Build SideStore only (Xcode 26)", or on your own Mac with Xcode 26 or newer run `bash build-on-mac.sh`.

The sign-in patch is based on https://github.com/SideStore/SideSign/pull/13 by olivame, extended to
the two-factor step. LiveContainer and SideStore belong to their authors and keep their own licences.
Not an official build. Delete this once an official release signs in again.
