-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The SMB session: which state changes are allowed, and what that guarantees.--
-- tools/check-transitions.sh asks the compiled Zig code about every pair of states and compares the
-- answers with this relation.

module SMBABI.Transitions

import SMBABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidSessionTransition : SessionState -> SessionState -> Type where
  ||| The dialect is agreed.
  Negotiate : ValidSessionTransition SSIdle SSNegotiated
  ||| The user has authenticated.
  Authenticate : ValidSessionTransition SSNegotiated SSAuthenticated
  ||| The first share is connected.
  ConnectTree : ValidSessionTransition SSAuthenticated SSTreeConnected
  ||| The first file is opened.
  OpenFile : ValidSessionTransition SSTreeConnected SSFileOpen
  ||| The last file is closed.
  CloseFiles : ValidSessionTransition SSFileOpen SSTreeConnected
  ||| The last share is disconnected.
  DisconnectTrees : ValidSessionTransition SSTreeConnected SSAuthenticated
  ||| The connection ends early.
  AbortNegotiated : ValidSessionTransition SSNegotiated SSDisconnecting
  ||| The user logs off.
  Logoff : ValidSessionTransition SSAuthenticated SSDisconnecting
  ||| The connection ends with a share connected.
  AbortTree : ValidSessionTransition SSTreeConnected SSDisconnecting
  ||| The connection ends with a file open.
  AbortFile : ValidSessionTransition SSFileOpen SSDisconnecting
  ||| Everything is released.
  Cleanup : ValidSessionTransition SSDisconnecting SSIdle

||| A run of the server: one allowed change after another.
public export
data Run : SessionState -> SessionState -> Type where
  Done : Run s s
  (::) : ValidSessionTransition a b -> Run b c -> Run a c

||| At some point the run is in state `m`.
public export
data Visits : (m : SessionState) -> Run a c -> Type where
  Now   : {0 run : Run m c} -> Visits m run
  Later : Visits m rest -> Visits m (step :: rest)

||| The states a server can be in without ever having been in SSAuthenticated.
public export
data Before : SessionState -> Type where
  BeforeIdle : Before SSIdle
  BeforeNegotiated : Before SSNegotiated
  BeforeDisconnecting : Before SSDisconnecting

||| One change either stays among those states or leads into SSAuthenticated.
step : ValidSessionTransition a b -> Before a -> Either (Before b) (b = SSAuthenticated)
step Negotiate BeforeIdle = Left BeforeNegotiated
step Authenticate BeforeNegotiated = Right Refl
step AbortNegotiated BeforeNegotiated = Left BeforeDisconnecting
step Cleanup BeforeDisconnecting = Left BeforeIdle

||| A run that starts there ends there, unless it passes through SSAuthenticated.
public export
gate : Before a -> (run : Run a c) -> Either (Before c) (Visits SSAuthenticated run)
gate b Done = Left b
gate b (s :: rest) = case step s b of
  Left b' => case gate b' rest of
    Left end => Left end
    Right v  => Right (Later v)
  Right Refl => Right (Later Now)

||| No file is open unless a user has authenticated.
public export
fileNeedsAuthentication : (run : Run SSIdle SSFileOpen) -> Visits SSAuthenticated run
fileNeedsAuthentication run = case gate BeforeIdle run of
  Right v => v
  Left _ impossible

||| No share is connected unless a user has authenticated.
public export
treeNeedsAuthentication : (run : Run SSIdle SSTreeConnected) -> Visits SSAuthenticated run
treeNeedsAuthentication run = case gate BeforeIdle run of
  Right v => v
  Left _ impossible
