# Best Practice Analyzer rules

`BPARules.json` is a copy of the standard rule set published by Microsoft in
[microsoft/Analysis-Services](https://github.com/microsoft/Analysis-Services/tree/master/BestPracticeRules)
(MIT licence). It is kept in the repository so every CI run checks the model
against exactly the same rules.

CI runs Tabular Editor 2 with these rules on every pull request:
rules with severity 3 (errors) fail the build, severity 1-2 are reported as warnings.

Deliberate exceptions are documented in the model itself with the
`BestPracticeAnalyzer_IgnoreRules` annotation (for example, ISO date format
`yyyy-mm-dd` instead of `mm/dd/yyyy`).
