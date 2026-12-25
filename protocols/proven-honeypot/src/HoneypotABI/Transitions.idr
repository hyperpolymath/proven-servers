-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the honeypot server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module HoneypotABI.Transitions

import HoneypotABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidServerTransition : ServerState -> ServerState -> Type where
  ||| From Idle to Deployed.
  IdleToDeployed : ValidServerTransition HPIdle HPDeployed
  ||| From Deployed to Engaged.
  DeployedToEngaged : ValidServerTransition HPDeployed HPEngaged
  ||| From Deployed to Shutdown.
  DeployedToShutdown : ValidServerTransition HPDeployed HPShutdown
  ||| From Engaged to Deployed.
  EngagedToDeployed : ValidServerTransition HPEngaged HPDeployed
  ||| From Engaged to Shutdown.
  EngagedToShutdown : ValidServerTransition HPEngaged HPShutdown
  ||| From Shutdown to Idle.
  ShutdownToIdle : ValidServerTransition HPShutdown HPIdle

||| A run of the server: one allowed change after another.
public export
data Run : ServerState -> ServerState -> Type where
  Done : Run s s
  (::) : ValidServerTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : ServerState) -> Run HPIdle s
reached HPIdle = Done
reached HPDeployed = IdleToDeployed :: Done
reached HPEngaged = IdleToDeployed :: DeployedToEngaged :: Done
reached HPShutdown = IdleToDeployed :: DeployedToShutdown :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : ServerState) -> (t : ServerState ** ValidServerTransition s t)
neverStuck HPIdle = (_ ** IdleToDeployed)
neverStuck HPDeployed = (_ ** DeployedToEngaged)
neverStuck HPEngaged = (_ ** EngagedToDeployed)
neverStuck HPShutdown = (_ ** ShutdownToIdle)
