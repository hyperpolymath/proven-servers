-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
--
-- The states of the metrics server and the changes between them, written down from the table in
-- the Zig code. tools/check-transitions.sh asks the compiled code about every pair of states, so
-- neither side can change alone.

module MetricsABI.Transitions

import MetricsABI.Types

%default total

||| The state changes that the server allows.
public export
data ValidCollectorTransition : CollectorState -> CollectorState -> Type where
  ||| From Idle to Configured.
  IdleToConfigured : ValidCollectorTransition CSIdle CSConfigured
  ||| From Configured to Idle: all targets removed.
  ConfiguredToIdle : ValidCollectorTransition CSConfigured CSIdle
  ||| From Configured to Scraping.
  ConfiguredToScraping : ValidCollectorTransition CSConfigured CSScraping
  ||| From Configured to Stopping.
  ConfiguredToStopping : ValidCollectorTransition CSConfigured CSStopping
  ||| From Scraping to Alerting.
  ScrapingToAlerting : ValidCollectorTransition CSScraping CSAlerting
  ||| From Scraping to Stopping.
  ScrapingToStopping : ValidCollectorTransition CSScraping CSStopping
  ||| From Alerting to Stopping.
  AlertingToStopping : ValidCollectorTransition CSAlerting CSStopping
  ||| From Stopping to Idle.
  StoppingToIdle : ValidCollectorTransition CSStopping CSIdle

||| A run of the server: one allowed change after another.
public export
data Run : CollectorState -> CollectorState -> Type where
  Done : Run s s
  (::) : ValidCollectorTransition a b -> Run b c -> Run a c

||| Every state can be reached from Idle.
public export
reached : (s : CollectorState) -> Run CSIdle s
reached CSIdle = Done
reached CSConfigured = IdleToConfigured :: Done
reached CSScraping = IdleToConfigured :: ConfiguredToScraping :: Done
reached CSAlerting = IdleToConfigured :: ConfiguredToScraping :: ScrapingToAlerting :: Done
reached CSStopping = IdleToConfigured :: ConfiguredToStopping :: Done

||| The server is never stuck: every state has a change that leads on.
public export
neverStuck : (s : CollectorState) -> (t : CollectorState ** ValidCollectorTransition s t)
neverStuck CSIdle = (_ ** IdleToConfigured)
neverStuck CSConfigured = (_ ** ConfiguredToIdle)
neverStuck CSScraping = (_ ** ScrapingToAlerting)
neverStuck CSAlerting = (_ ** AlertingToStopping)
neverStuck CSStopping = (_ ** StoppingToIdle)
