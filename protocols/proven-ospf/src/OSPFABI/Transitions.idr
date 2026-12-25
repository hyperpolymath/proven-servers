-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the ospf server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module OSPFABI.Transitions

import OSPF.Types

%default total

||| The state changes that the server allows.
public export
data ValidNeighborTransition : NeighborState -> NeighborState -> Type where
  ||| From Down to Attempt: NBMA only.
  DownToAttempt : ValidNeighborTransition Down Attempt
  ||| From Down to Init: received Hello.
  DownToInit : ValidNeighborTransition Down Init
  ||| From Attempt to Down.
  AttemptToDown : ValidNeighborTransition Attempt Down
  ||| From Attempt to Init: received Hello.
  AttemptToInit : ValidNeighborTransition Attempt Init
  ||| From Init to Down.
  InitToDown : ValidNeighborTransition Init Down
  ||| From Init to TwoWay: 2-Way received.
  InitToTwoWay : ValidNeighborTransition Init TwoWay
  ||| From TwoWay to Down.
  TwoWayToDown : ValidNeighborTransition TwoWay Down
  ||| From TwoWay to ExStart: adjacency decision.
  TwoWayToExStart : ValidNeighborTransition TwoWay ExStart
  ||| From ExStart to Down.
  ExStartToDown : ValidNeighborTransition ExStart Down
  ||| From ExStart to Exchange: negotiation done.
  ExStartToExchange : ValidNeighborTransition ExStart Exchange
  ||| From Exchange to Down.
  ExchangeToDown : ValidNeighborTransition Exchange Down
  ||| From Exchange to Loading: DD exchange complete.
  ExchangeToLoading : ValidNeighborTransition Exchange Loading
  ||| From Loading to Down.
  LoadingToDown : ValidNeighborTransition Loading Down
  ||| From Loading to Full: LSAs loaded.
  LoadingToFull : ValidNeighborTransition Loading Full
  ||| From Full to Down: neighbor lost.
  FullToDown : ValidNeighborTransition Full Down

||| A run of the server: one allowed change after another.
public export
data Run : NeighborState -> NeighborState -> Type where
  Done : Run s s
  (::) : ValidNeighborTransition a b -> Run b c -> Run a c

||| Every state can be reached from Down.
public export
reached : (s : NeighborState) -> Run Down s
reached Down = Done
reached Attempt = DownToAttempt :: Done
reached Init = DownToInit :: Done
reached TwoWay = DownToInit :: InitToTwoWay :: Done
reached ExStart = DownToInit :: InitToTwoWay :: TwoWayToExStart :: Done
reached Exchange = DownToInit :: InitToTwoWay :: TwoWayToExStart :: ExStartToExchange :: Done
reached Loading = DownToInit :: InitToTwoWay :: TwoWayToExStart :: ExStartToExchange :: ExchangeToLoading :: Done
reached Full = DownToInit :: InitToTwoWay :: TwoWayToExStart :: ExStartToExchange :: ExchangeToLoading :: LoadingToFull :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : NeighborState) -> (t : NeighborState ** ValidNeighborTransition s t)
neverStuck Down = (_ ** DownToAttempt)
neverStuck Attempt = (_ ** AttemptToDown)
neverStuck Init = (_ ** InitToDown)
neverStuck TwoWay = (_ ** TwoWayToDown)
neverStuck ExStart = (_ ** ExStartToDown)
neverStuck Exchange = (_ ** ExchangeToDown)
neverStuck Loading = (_ ** LoadingToDown)
neverStuck Full = (_ ** FullToDown)
