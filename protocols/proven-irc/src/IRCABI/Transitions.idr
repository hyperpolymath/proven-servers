-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the irc server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module IRCABI.Transitions

import IRCABI.Layout

%default total

||| The state changes that the server allows.
public export
data ValidIRCTransition : IRCState -> IRCState -> Type where
  ||| From Disconnected to Connecting: implicit on TCP connect.
  DisconnectedToConnecting : ValidIRCTransition Disconnected Connecting
  ||| From Connecting to Registered: after NICK + USER.
  ConnectingToRegistered : ValidIRCTransition Connecting Registered
  ||| From Connecting to Quitting: QUIT before registration.
  ConnectingToQuitting : ValidIRCTransition Connecting Quitting
  ||| From Registered to InChannel: after JOIN.
  RegisteredToInChannel : ValidIRCTransition Registered InChannel
  ||| From Registered to Quitting: QUIT.
  RegisteredToQuitting : ValidIRCTransition Registered Quitting
  ||| From InChannel to Registered: after PART last channel.
  InChannelToRegistered : ValidIRCTransition InChannel Registered
  ||| From InChannel to Quitting: QUIT.
  InChannelToQuitting : ValidIRCTransition InChannel Quitting

||| A run of the server: one allowed change after another.
public export
data Run : IRCState -> IRCState -> Type where
  Done : Run s s
  (::) : ValidIRCTransition a b -> Run b c -> Run a c

||| Every state can be reached from Disconnected.
public export
reached : (s : IRCState) -> Run Disconnected s
reached Disconnected = Done
reached Connecting = DisconnectedToConnecting :: Done
reached Registered = DisconnectedToConnecting :: ConnectingToRegistered :: Done
reached InChannel = DisconnectedToConnecting :: ConnectingToRegistered :: RegisteredToInChannel :: Done
reached Quitting = DisconnectedToConnecting :: ConnectingToQuitting :: Done

||| Quitting is final: no change leads out of it.
public export
quittingIsFinal : ValidIRCTransition Quitting s -> Void
quittingIsFinal DisconnectedToConnecting impossible
