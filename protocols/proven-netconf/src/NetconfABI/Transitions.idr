-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the netconf server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module NetconfABI.Transitions

import NetconfABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidNetconfTransition : NetconfState -> NetconfState -> Type where
  ||| From Idle to Connected.
  IdleToConnected : ValidNetconfTransition NCIdle NCConnected
  ||| From Connected to Locked.
  ConnectedToLocked : ValidNetconfTransition NCConnected NCLocked
  ||| From Connected to Editing.
  ConnectedToEditing : ValidNetconfTransition NCConnected NCEditing
  ||| From Connected to Closing.
  ConnectedToClosing : ValidNetconfTransition NCConnected NCClosing
  ||| From Locked to Connected: unlock.
  LockedToConnected : ValidNetconfTransition NCLocked NCConnected
  ||| From Locked to Editing.
  LockedToEditing : ValidNetconfTransition NCLocked NCEditing
  ||| From Locked to Closing.
  LockedToClosing : ValidNetconfTransition NCLocked NCClosing
  ||| From Editing to Connected: commit/discard.
  EditingToConnected : ValidNetconfTransition NCEditing NCConnected
  ||| From Editing to Locked: commit/discard with lock.
  EditingToLocked : ValidNetconfTransition NCEditing NCLocked
  ||| From Editing to Closing.
  EditingToClosing : ValidNetconfTransition NCEditing NCClosing
  ||| From Closing to Idle.
  ClosingToIdle : ValidNetconfTransition NCClosing NCIdle
  ||| From Terminated to Idle.
  TerminatedToIdle : ValidNetconfTransition NCTerminated NCIdle

||| A run of the server: one allowed change after another.
public export
data Run : NetconfState -> NetconfState -> Type where
  Done : Run s s
  (::) : ValidNetconfTransition a b -> Run b c -> Run a c

||| The states that can be reached from Idle.
public export
data Known : NetconfState -> Type where
  KnownIdle : Known NCIdle
  KnownConnected : Known NCConnected
  KnownLocked : Known NCLocked
  KnownEditing : Known NCEditing
  KnownClosing : Known NCClosing

||| Each of them can indeed be reached.
public export
reached : Known s -> Run NCIdle s
reached KnownIdle = Done
reached KnownConnected = IdleToConnected :: Done
reached KnownLocked = IdleToConnected :: ConnectedToLocked :: Done
reached KnownEditing = IdleToConnected :: ConnectedToEditing :: Done
reached KnownClosing = IdleToConnected :: ConnectedToClosing :: Done

||| A change leads to one of them.
public export
knownStep : ValidNetconfTransition a b -> Known b
knownStep IdleToConnected = KnownConnected
knownStep ConnectedToLocked = KnownLocked
knownStep ConnectedToEditing = KnownEditing
knownStep ConnectedToClosing = KnownClosing
knownStep LockedToConnected = KnownConnected
knownStep LockedToEditing = KnownEditing
knownStep LockedToClosing = KnownClosing
knownStep EditingToConnected = KnownConnected
knownStep EditingToLocked = KnownLocked
knownStep EditingToClosing = KnownClosing
knownStep ClosingToIdle = KnownIdle
knownStep TerminatedToIdle = KnownIdle

||| So a run from Idle never leaves them.
public export
staysKnown : Known a -> Run a c -> Known c
staysKnown known Done = known
staysKnown _ (s :: rest) = staysKnown (knownStep s) rest

||| No run from Idle ever gets to Terminated: the table has no way in.
public export
terminatedNeverReached : Run NCIdle NCTerminated -> Void
terminatedNeverReached run = case staysKnown KnownIdle run of _ impossible

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : NetconfState) -> (t : NetconfState ** ValidNetconfTransition s t)
neverStuck NCIdle = (_ ** IdleToConnected)
neverStuck NCConnected = (_ ** ConnectedToLocked)
neverStuck NCLocked = (_ ** LockedToConnected)
neverStuck NCEditing = (_ ** EditingToConnected)
neverStuck NCClosing = (_ ** ClosingToIdle)
neverStuck NCTerminated = (_ ** TerminatedToIdle)
