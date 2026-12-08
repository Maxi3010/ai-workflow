# Idea: SAP MCP server for ABAP Cloud and RAP

Status: idea, nothing built yet (December 2026). This will become its own repo.

## The problem

Claude and Codex are good at ABAP, but they work blind. They don't see the system: which CDS views exist, what a behavior definition looks like, which APIs are released for ABAP Cloud, whether ATC complains. So they guess, and in SAP guessing is expensive.

An MCP server gives the agents tools to look into the system themselves and to check their own work.

## What already exists

There are already quite a few MCP servers that wrap the ADT REST API (ABAP Development Tools): reading and writing objects, sometimes unit tests, ATC or transports. SAP itself offers official MCP servers for CAP, Fiori, UI5 and an ADT server for VS Code. A good overview is [sap-ai-mcp-servers](https://github.com/marianfoo/sap-ai-mcp-servers).

So "yet another ADT bridge" is not the idea. Nobody stands out for **RAP** and **Clean Core** specifically.

## What would make this one different

A server that knows the RAP way of building things and won't let the agent leave the clean core:

- **RAP scaffolding with real objects:** table, CDS root view entity, behavior definition, projection, service definition and binding, as one coherent step instead of five loose files.
- **Released-API guardrail:** before the agent uses a class, table or CDS view, the server checks whether it's released for ABAP Cloud (C1 contract) and suggests the released successor if not.
- **Check loop:** activate, run ABAP Unit, run ATC, and give the agent the findings as structured data, so it can fix things itself.
- **Read-only by default:** writing only to a dedicated package (for example `ZAI_*`) and only on dev systems. Transports are never released by the agent.
- **Works with the free BTP ABAP environment trial**, so anyone can try it without access to a company system.

## First version (MVP)

- [ ] Connect to a BTP ABAP environment (trial) via ADT REST, log in with OAuth.
- [ ] Tools: `search_objects`, `read_source`, `check_released_api`, `run_unit_tests`, `run_atc`.
- [ ] Scaffold a simple RAP business object end to end in a demo package.
- [ ] Works in Claude Code and Codex (both speak MCP).
- [ ] README with a GIF: agent builds a small RAP app, ATC finds an issue, agent fixes it.

## Open questions

- TypeScript or Python? Most existing ADT servers are TypeScript (`abap-adt-api`).
- How to handle authentication cleanly for BTP vs. on-prem S/4HANA.
- Check that the usage fits the SAP API policy (ADT for developer tooling should be fine, still to be checked).
