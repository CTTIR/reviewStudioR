# Public workflow actions

All mutations require an observed revision. Roles and eligibility are enforced by the service. Optional fields are listed after the semicolon.

| R function | Backend action | UI module | Required; optional fields |
|---|---|---|---|
| rs_register_run | run | search | id, source, platform, query, date, phase; seeds, filters, archive, peer_review |
| rs_import_records | import | search | run, rows;  |
| rs_finish_run | finish_run | search | run, count, status; note |
| rs_merge_reports | dedup | search | from_report, into_report, basis;  |
| rs_split_record | split_record | search | report, record, new_report, title, basis; abstract, doi, pmid |
| rs_correct_report | correct_report | search | report, title, basis; abstract |
| rs_vote | vote | screening | report, stage, original, seed, kind, basis, location; reason, lists |
| rs_adjudicate | adjudicate | screening | report, stage, original, seed, kind, basis, location; reason, lists |
| rs_retrieve | retrieve | screening | report, status, basis;  |
| rs_record_gap | gap | screening | report, basis;  |
| rs_link | link | discovery | report, study, component, basis;  |
| rs_resolve_link | resolve_link | discovery | report, study, component, basis, status;  |
| rs_freeze_forward | freeze_forward | discovery | ;  |
| rs_freeze_baseline | baseline | discovery | ;  |
| rs_add_edge | edge | discovery | task, title, component, relation, location, date; report, doi, pmid, abstract |
| rs_inspect | inspect | discovery | task, status, basis; count |
| rs_set_rights | rights | evidence | report, allow, basis;  |
| rs_clock | clock | reporting | action; segment, stage |
| rs_close | lock | reporting | status, basis;  |
| rs_define_field | field | synthesis | id, label, instruction, type;  |
| rs_save_result | result | synthesis | study, report, component, comparison, outcome, visit, population, field, measurement, basis; arm, value, units, uncertainty, anchors, manual_location, manual_excerpt, suggestion, supersedes |
| rs_verify_result | verify | synthesis | id, verdict, basis;  |
| rs_save_assessment | assessment | synthesis | outcome, basis, scope, tool, version, domain, judgement, location, comparison, result; study, supersedes |
| rs_verify_assessment | verify_assessment | synthesis | id, verdict, basis;  |
| rs_set_membership | membership | reporting | study, eligible, independent, heldout, basis;  |
