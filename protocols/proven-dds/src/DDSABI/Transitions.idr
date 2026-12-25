-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the dds server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module DDSABI.Transitions

import DDSABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidParticipantTransition : ParticipantState -> ParticipantState -> Type where
  ||| From Idle to Joined.
  IdleToJoined : ValidParticipantTransition PSIdle PSJoined
  ||| From Joined to Publishing.
  JoinedToPublishing : ValidParticipantTransition PSJoined PSPublishing
  ||| From Joined to Subscribing.
  JoinedToSubscribing : ValidParticipantTransition PSJoined PSSubscribing
  ||| From Joined to Leaving.
  JoinedToLeaving : ValidParticipantTransition PSJoined PSLeaving
  ||| From Publishing to Joined: all writers removed.
  PublishingToJoined : ValidParticipantTransition PSPublishing PSJoined
  ||| Stays in Publishing: more writers.
  StayPublishing : ValidParticipantTransition PSPublishing PSPublishing
  ||| From Publishing to Subscribing: add reader, remove writers.
  PublishingToSubscribing : ValidParticipantTransition PSPublishing PSSubscribing
  ||| From Publishing to Leaving.
  PublishingToLeaving : ValidParticipantTransition PSPublishing PSLeaving
  ||| From Subscribing to Joined: all readers removed.
  SubscribingToJoined : ValidParticipantTransition PSSubscribing PSJoined
  ||| From Subscribing to Publishing: add writer, remove readers.
  SubscribingToPublishing : ValidParticipantTransition PSSubscribing PSPublishing
  ||| Stays in Subscribing: more readers.
  StaySubscribing : ValidParticipantTransition PSSubscribing PSSubscribing
  ||| From Subscribing to Leaving.
  SubscribingToLeaving : ValidParticipantTransition PSSubscribing PSLeaving
  ||| From Leaving to Idle.
  LeavingToIdle : ValidParticipantTransition PSLeaving PSIdle

||| A run of the server: one allowed change after another.
public export
data Run : ParticipantState -> ParticipantState -> Type where
  Done : Run s s
  (::) : ValidParticipantTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : ParticipantState) -> Run PSIdle s
reached PSIdle = Done
reached PSJoined = IdleToJoined :: Done
reached PSPublishing = IdleToJoined :: JoinedToPublishing :: Done
reached PSSubscribing = IdleToJoined :: JoinedToSubscribing :: Done
reached PSLeaving = IdleToJoined :: JoinedToLeaving :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : ParticipantState) -> (t : ParticipantState ** ValidParticipantTransition s t)
neverStuck PSIdle = (_ ** IdleToJoined)
neverStuck PSJoined = (_ ** JoinedToPublishing)
neverStuck PSPublishing = (_ ** PublishingToJoined)
neverStuck PSSubscribing = (_ ** SubscribingToJoined)
neverStuck PSLeaving = (_ ** LeavingToIdle)
