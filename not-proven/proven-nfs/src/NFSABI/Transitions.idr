-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the nfs server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module NFSABI.Transitions

import NFSABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidNFSTransition : NFSState -> NFSState -> Type where
  ||| From Idle to Mounted.
  IdleToMounted : ValidNFSTransition NFSIdle NFSMounted
  ||| From Mounted to FileOpen.
  MountedToFileOpen : ValidNFSTransition NFSMounted NFSFileOpen
  ||| From Mounted to Unmounting.
  MountedToUnmounting : ValidNFSTransition NFSMounted NFSUnmounting
  ||| From FileOpen to Mounted: all closed.
  FileOpenToMounted : ValidNFSTransition NFSFileOpen NFSMounted
  ||| Stays in FileOpen: more opens.
  StayFileOpen : ValidNFSTransition NFSFileOpen NFSFileOpen
  ||| From FileOpen to Locked.
  FileOpenToLocked : ValidNFSTransition NFSFileOpen NFSLocked
  ||| From FileOpen to Busy: I/O.
  FileOpenToBusy : ValidNFSTransition NFSFileOpen NFSBusy
  ||| From FileOpen to Unmounting.
  FileOpenToUnmounting : ValidNFSTransition NFSFileOpen NFSUnmounting
  ||| From Locked to FileOpen: unlock.
  LockedToFileOpen : ValidNFSTransition NFSLocked NFSFileOpen
  ||| From Locked to Busy: I/O.
  LockedToBusy : ValidNFSTransition NFSLocked NFSBusy
  ||| From Locked to Unmounting.
  LockedToUnmounting : ValidNFSTransition NFSLocked NFSUnmounting
  ||| From Busy to FileOpen: I/O done.
  BusyToFileOpen : ValidNFSTransition NFSBusy NFSFileOpen
  ||| From Busy to Locked: I/O done, lock held.
  BusyToLocked : ValidNFSTransition NFSBusy NFSLocked
  ||| From Busy to Unmounting.
  BusyToUnmounting : ValidNFSTransition NFSBusy NFSUnmounting
  ||| From Unmounting to Idle.
  UnmountingToIdle : ValidNFSTransition NFSUnmounting NFSIdle

||| A run of the server: one allowed change after another.
public export
data Run : NFSState -> NFSState -> Type where
  Done : Run s s
  (::) : ValidNFSTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : NFSState) -> Run NFSIdle s
reached NFSIdle = Done
reached NFSMounted = IdleToMounted :: Done
reached NFSFileOpen = IdleToMounted :: MountedToFileOpen :: Done
reached NFSLocked = IdleToMounted :: MountedToFileOpen :: FileOpenToLocked :: Done
reached NFSBusy = IdleToMounted :: MountedToFileOpen :: FileOpenToBusy :: Done
reached NFSUnmounting = IdleToMounted :: MountedToUnmounting :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : NFSState) -> (t : NFSState ** ValidNFSTransition s t)
neverStuck NFSIdle = (_ ** IdleToMounted)
neverStuck NFSMounted = (_ ** MountedToFileOpen)
neverStuck NFSFileOpen = (_ ** FileOpenToMounted)
neverStuck NFSLocked = (_ ** LockedToFileOpen)
neverStuck NFSBusy = (_ ** BusyToFileOpen)
neverStuck NFSUnmounting = (_ ** UnmountingToIdle)
