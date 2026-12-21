# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Stack

Native SwiftUI, iOS 27.1 SDK or later, built and tested on Dan's MacBook (Xcode 27.3). Stated by Dan: "we are building natively".

## Users

Dan, a solo developer who has AI agents write code and push it to GitHub. He opens the app on his iPhone Duo, away from the Mac, to read what the agents wrote, judge it, and fix small things on the spot.

## Product Purpose

A mobile IDE for the iPhone Duo. It opens a GitHub repository as a project file tree, lets Dan read any file and see what an agent changed, and lets him edit a file and commit it. Success: Dan can review an agent's branch on the phone without opening the Mac.

## Positioning

Built for the Duo's two screens and for reviewing agent-written code, not for writing a project from scratch on a phone.

## Operating Context

- Code lives on GitHub. The app reads and writes through GitHub; the MacBook is only where this app itself is built and tested.
- The home screen is the project file tree.
- Closed Duo (outer screen): one column. Open Duo (inner screen): file tree beside the code.

## Capabilities and Constraints

- Confirmed: browse the file tree, read files, review changes, edit files and commit (full editing).
- Layout rules for the Duo are in CLAUDE.md and are binding.
- Undecided: pull request comments and approve/merge from the app; a direct connection to the Mac for uncommitted work.

## Brand Commitments

- Liquid Glass theme, focused on code review (Dan's words).
- Working name "Duo IDE" (repo `Duo-ide`); not confirmed as the final app name.

## Evidence on Hand

No screenshots, logo or sample content yet. Dan's own GitHub repositories are the real content.

## Product Principles

- Review first: what the agent changed is always one step away.
- Code is the content; controls float over it and never cover it.
- The fold changes the layout, never the task.
- A fix on the phone is small: one file, one commit.
