# NeoChess

A real-time multiplayer chess application for iOS built with SwiftUI and Firebase.

## Overview

NeoChess is a multiplayer chess app that handles real-time gameplay between players. The app includes a matchmaking system, live game synchronization, and a clean neomorphic interface.

## Features

### Chess Gameplay
The game logic is built on top of ChessKit and ChessboardKit libraries. The board handles standard chess rules including move validation, check detection, and all special moves (castling, en passant, promotion).

Game state is fully synchronized through Firebase Firestore, with real-time updates for both players. Each move triggers an immediate update that propagates to the opponent's device.

The timer system runs independently on each client but stays synchronized with server time to prevent cheating. When a player makes a move, their timer stops and the opponent's timer starts. The system handles time control formats like 5+3 (five minutes with three second increment per move).

Game endings are detected automatically - checkmate, stalemate, resignation, timeout, and draw offers are all supported. When a game ends, both players see the result immediately with the appropriate game-over state.

### Matchmaking
The matchmaking queue uses a distributed locking system to prevent race conditions when multiple players search simultaneously. This was one of the more complex parts to get right - the system needs to ensure that when three players search at once, exactly one match is created and one player remains in queue, without any player ending up in multiple games.

The algorithm works by:
- Each player joins the queue with a timestamp and version number
- When searching, players query for others with the same time control
- A Firestore transaction atomically locks both players and increments their version counters
- If the transaction detects that either player was already matched (version changed), it fails and tries the next candidate
- Once locked, both players are immediately marked as matched and removed from the queue

This prevents the bug where Player A matches with Player B, then Player C matches with Player A before A's status updates, causing A to end up in two games.

### Authentication
Google Sign-In integration through Firebase Auth. User profiles include display name and photo which appear in the game interface and matchmaking queue.

### UI Design
The interface uses a neomorphic design style with soft shadows and subtle depth effects. The color scheme is light with muted tones. All interactive elements have the characteristic "pressed" state animation.

## Technical Details

### Architecture
The project follows a feature-based structure:
- `Core/` - Reusable components and utilities
- `Features/` - Auth, Game, Home, and Matchmaking modules
- `Services/` - Firebase interactions and local storage

Each feature has its own Views, ViewModels, Models, and Services where needed.

### Dependencies
- Firebase iOS SDK (Auth, Firestore)
- GoogleSignIn
- ChessKit (chess engine and logic)
- ChessboardKit (board UI rendering)
- Neumorphic (design system)

### Data Model
Games are stored in Firestore with the following structure:
- Player information (IDs, names, photos)
- Board state (FEN notation)
- Move history
- Timer values for both players
- Game status and result

The matchmaking queue is a separate collection where each entry represents a player waiting for a match. Entries include the player's details, preferred time control, and locking metadata.

## Setup

1. Clone the repository
2. Open `NeoChess.xcodeproj` in Xcode
3. Add your `GoogleService-Info.plist` file (not included in repo)
4. Configure Firebase project with Firestore and Google Auth enabled
5. Build and run on iOS 17.0+

### Firestore Rules
The database uses security rules that verify user authentication and ensure players can only write to their own queue entries and games they're participating in.

## Testing

Integration tests are included that verify the matchmaking system under concurrent load. The tests use the actual Firestore database (not mocks) to catch real race conditions.

Run tests with Cmd+U in Xcode.

## Development

Built by Francesco Albano.

## License

Private project. All rights reserved.
