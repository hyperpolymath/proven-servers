-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the diode server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module DiodeABI.Transitions

import DiodeABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidGatewayTransition : GatewayState -> GatewayState -> Type where
  ||| From Idle to Configured.
  IdleToConfigured : ValidGatewayTransition GSIdle GSConfigured
  ||| Stays in Configured: enqueue more.
  StayConfigured : ValidGatewayTransition GSConfigured GSConfigured
  ||| From Configured to Validating.
  ConfiguredToValidating : ValidGatewayTransition GSConfigured GSValidating
  ||| From Configured to Shutdown.
  ConfiguredToShutdown : ValidGatewayTransition GSConfigured GSShutdown
  ||| From Transferring to Configured: queue empty.
  TransferringToConfigured : ValidGatewayTransition GSTransferring GSConfigured
  ||| Stays in Transferring.
  StayTransferring : ValidGatewayTransition GSTransferring GSTransferring
  ||| From Transferring to Validating: next segment.
  TransferringToValidating : ValidGatewayTransition GSTransferring GSValidating
  ||| From Transferring to Shutdown.
  TransferringToShutdown : ValidGatewayTransition GSTransferring GSShutdown
  ||| From Validating to Transferring.
  ValidatingToTransferring : ValidGatewayTransition GSValidating GSTransferring
  ||| Stays in Validating: more segments.
  StayValidating : ValidGatewayTransition GSValidating GSValidating
  ||| From Validating to Shutdown.
  ValidatingToShutdown : ValidGatewayTransition GSValidating GSShutdown
  ||| From Shutdown to Idle.
  ShutdownToIdle : ValidGatewayTransition GSShutdown GSIdle

||| A run of the server: one allowed change after another.
public export
data Run : GatewayState -> GatewayState -> Type where
  Done : Run s s
  (::) : ValidGatewayTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : GatewayState) -> Run GSIdle s
reached GSIdle = Done
reached GSConfigured = IdleToConfigured :: Done
reached GSTransferring = IdleToConfigured :: ConfiguredToValidating :: ValidatingToTransferring :: Done
reached GSValidating = IdleToConfigured :: ConfiguredToValidating :: Done
reached GSShutdown = IdleToConfigured :: ConfiguredToShutdown :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : GatewayState) -> (t : GatewayState ** ValidGatewayTransition s t)
neverStuck GSIdle = (_ ** IdleToConfigured)
neverStuck GSConfigured = (_ ** StayConfigured)
neverStuck GSTransferring = (_ ** TransferringToConfigured)
neverStuck GSValidating = (_ ** ValidatingToTransferring)
neverStuck GSShutdown = (_ ** ShutdownToIdle)
