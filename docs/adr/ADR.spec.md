# Architecture decision records

This document describes the file format of an architecture decision record, its purpose, how a record is to be treated and used, and how one is written and maintained.
It does not list the records: the records themselves are the worked examples.

A record treats one problem. It may hold what is wrong, the facts it rests on, what we care about, the options weighed, the decision and its reasons, what changes, what follows, and how it is checked.
Where a problem needs a full design, the record is that design, from the problem to the last implementation item.

Writing the record is half its value: it forces the reasoning into the open where it can be disagreed with.
The other half is history: a reader years later can see why the system is the way it is and how long each decision governed the work.

## Wording

A set of poor habits showed up while this document and the records derived from it were written.
Each rule below names one habit. The rules are entries of the form described under [Rules](#rules).
In each, `wrong` shows the habit, and `example` says the same thing plainly.
Together they apply `rule_adr_text_plain_language_jargon_in_terms` to the words themselves.

```yaml
- name: rule_adr_wording_one_point_per_sentence
  rule: |
    A sentence makes one point. A sentence that needs a semicolon, or a
    phrase inserted between commas, to hold together is split. A semicolon
    that separates the items of a list, such as the choices of a question,
    joins no sentences and stays.
  desc: |
    a long sentence makes the reader hold several clauses in mind before
    its point arrives, and a reader who skims takes only the first clause.
  example: |
    "Every CSI call passes through the gRPC server's interceptor, the one
    step all calls share. The interceptor only logs. Each call checks its
    own request, reads its own IDs and chooses its own answer."
  wrong: |
    "Every CSI call passes one shared step, the gRPC server's interceptor,
    and it only logs; the checks of the request, the reading of its IDs and
    the choice of the answer are written out again inside each call."

- name: rule_adr_wording_short_sentences_one_step_each
  rule: |
    A sentence is short enough to read once and understand.
    As a guide, it has fewer than twenty-five words.
    An idea that needs more is told in several sentences, one step each.
    The steps come in the order the reader needs them: what the idea is about, what happens, then why it matters or what follows.
    The text is written for an average reader, who knows the field but not this project or its code.
  desc: |
    a reader takes in one step at a time.
    A long sentence makes them hold several steps at once, and its point comes last.
    Short sentences in order can be followed by someone who has not seen the code.
  example: |
    "Once the plugin reports version 17, the parser answers `vm-vol` for a VM disk.
    The snapshot path knows only `images`.
    So it stops with an error, and the rollback fails.
    The clone of the snapshot then stays mounted on the node."
  wrong: |
    "Once the plugin reports version 17 the parser it inherits answers `vm-vol` for a VM disk where it answered `images` before, which the snapshot path, knowing only `images`, refuses with an error, so that every rollback fails after the clone of the snapshot was mounted and before its cleanup runs, leaving the clone mounted on the node."

- name: rule_adr_wording_one_sentence_per_line
  rule: |
    Each sentence of prose stands on a line of its own.
    A line is not broken inside a sentence to fit a width.
    In a list item, the first sentence follows the marker.
    Each further sentence starts a line of its own, indented like the item's text.
    Table rows, code blocks, headings and quoted words of others keep their own form.
  desc: |
    a reader sees where each point starts and ends.
    A change to one sentence changes one line.
    So a diff shows what changed, not a paragraph wrapped again.
    The editor wraps a long line on the screen.
  example: |
    "The plugins report 17 to a pve-storage that implements it.
    On libpve-storage-perl 9.1.12 to 9.1.16 they report 16.
    Below that nothing changes."
  wrong: |
    a paragraph wrapped at 78 columns, where one added word moves every line after it, and a sentence that starts in the middle of a line.

- name: rule_adr_wording_actions_as_verbs
  rule: |
    An action is written as a verb, with whoever acts as its subject, not
    as a noun made from the verb.
  desc: |
    a noun made from a verb hides who does what: "the reading of its IDs"
    does not say what reads them.
  example: |
    "the call reads its IDs"; "the call chooses its answer"; "this
    document accepts the cost".
  wrong: |
    "the reading of its IDs"; "the choice of the answer"; "the price that
    is accepted".

- name: rule_adr_wording_concrete_facts
  rule: |
    A fact is stated as what happens, not as an abstract phrase that
    stands for it.
  desc: |
    a reader can check a concrete fact against the code or the lab; an
    abstract phrase has to be decoded first, and two readers decode it
    differently.
  example: |
    "Kubernetes never sends this request"; "every snapshot create gets
    slower".
  wrong: |
    "the finding meets no step of the operational stage"; "a price that
    falls on operation".

- name: rule_adr_wording_no_definition_inside_a_sentence
  rule: |
    A term is defined in Terms, or in a sentence of its own before it is
    used, never as a phrase inserted into the sentence that uses it.
  desc: |
    an inserted definition makes the sentence twice as long and pushes its
    point to the end.
  example: |
    "This document fixes each call of the iSCSI build where it fails.
    Should it fix this finding too?"
  wrong: |
    "Does the repair this document decides, each call of the iSCSI build
    fixed where it fails, take this finding?"

- name: rule_adr_wording_plain_phrase_over_coined_term
  rule: |
    Where a plain phrase says the same, it is written instead of a term the
    record coins. A coined term that stays is in Terms.
  desc: |
    the author lives with the record's own terms; a reader who opens the
    record at one section does not know them, and Terms is a detour even
    when it holds them.
  example: |
    "Should CreateSnapshot refuse it?" in place of "Does the repair take
    it?"; "a name the plugin makes (Table 1)" in place of "the plugin's
    form".
  wrong: |
    "the repair", "later work", "a fault of operation" and "the plugin's
    form" in sentences that could say what they mean.

- name: rule_adr_wording_plain_phrasing
  rule: |
    A thing is said the way one would say it to a colleague.
  desc: |
    formal phrasing reads as precise, but it makes the reader translate
    it, and the translation can go wrong.
  example: |
    "a request sent soon after a slow publish can be answered 'connection
    reset by peer'"; "a request can lack the volume ID, the node ID, or
    both".
  wrong: |
    "a request after a slow publish can meet a connection reset"; "an ID of
    the call is empty in two ways".

- name: rule_adr_wording_question_asks_about_behaviour
  rule: |
    A question put to a person for a decision is one plain sentence. A
    question about the system asks what the system does, not where the
    record files a finding. The rest follows the question. First comes
    what happens today and what is expected, where the question is about
    the system. Then come the reasons the question is open, as separate
    bullets, each opening with its claim. Last come the choices, each
    opening with a verb and ending with what it costs.
  desc: |
    the person who decides thinks about what the system does. A question
    about the record's bookkeeping, such as which list a finding goes in,
    cannot be answered without the whole record in mind. A question about
    the record or the process, such as its number or where its changelog
    lives, is asked as plainly, about the record or the process itself.
  example: |
    - **28. Should CreateSnapshot refuse a snapshot name that another volume
      already uses?** The finding is
      [bug_plugin_ctrl_create_snapshot_name_taken_on_other_volume_answers_ok](#bug_plugin_ctrl_create_snapshot_name_taken_on_other_volume_answers_ok).
      Today CreateSnapshot makes a second snapshot under the new volume and
      answers OK. The specification and csi-sanity (csi-test v5.6.0,
      `pkg/sanity/controller.go:1388`) expect AlreadyExists.
      [Question 2](#2-td_plugin_scope_every_finding_but_later_work) has this document fix every finding, so it covers this one. The
      question is open for two reasons:
      - Kubernetes never sends such a request. csi-snapshotter names each
        snapshot `snapshot-<UID>` of its VolumeSnapshot, and a VolumeSnapshot's
        source cannot change. Only csi-sanity or another CO sends one name with
        two volumes.
      - The fix costs every snapshot create. JovianDSS keeps a snapshot's name
        within its volume, so CreateSnapshot would have to read every snapshot
        of the pool before it makes one ([risk 12](#risks)).

      The choices:
      - fix it: CreateSnapshot answers AlreadyExists, csi-sanity's test
        passes, and every create pays for the read of the pool (risk 12,
        Testing step 22, one commit and about 50 lines in Table 6);
      - leave it for a later record, as
        [questions 10](#10-td_plugin_rest_connections_kept_alive_reset_fix_later) and [20](#20-td_plugin_ctrl_publish_node_not_checked) did with their faults: csi-sanity's
        test keeps failing, and the plugin breaks CSI v1.9.0 in a third
        place. Risk 12, Testing step 22 and that cost are dropped.
  wrong: |
    - **28. Does the repair this document decides, each call of the iSCSI build
      fixed where it fails
      ([aopt_plugin_iscsi_repair_each_call_in_place](#aopt_plugin_iscsi_repair_each_call_in_place)), take
      [bug_plugin_ctrl_create_snapshot_name_taken_on_other_volume_answers_ok](#bug_plugin_ctrl_create_snapshot_name_taken_on_other_volume_answers_ok),
      or is that finding a third exception to compatibility with CSI v1.9.0?**
      [Question 2](#2-td_plugin_scope_every_finding_but_later_work) takes every finding, this one among them, but the
      finding meets no step of the operational stage: csi-snapshotter names each
      snapshot `snapshot-<UID>` of its VolumeSnapshot, whose source cannot
      change, so Kubernetes never sends one name with two source volumes; only
      csi-sanity's test of it (csi-test v5.6.0, `pkg/sanity/controller.go:1388`)
      or another CO does. Its fix has a price that falls on operation:
      JovianDSS keeps a snapshot's name within its volume, so CreateSnapshot
      would read every snapshot of the pool before each create
      ([risk 12](#risks)). The choices:
      - the repair takes it: CreateSnapshot answers AlreadyExists to a name
        taken on another volume, csi-sanity's test passes, and every snapshot
        create reads the snapshots of the pool, with risk 12, Testing step 22
        and the commit and about 50 lines of Table 6 that come with it;
      - a third exception, a fault left to later work as those of
        [questions 10](#10-td_plugin_rest_connections_kept_alive_reset_fix_later) and [20](#20-td_plugin_ctrl_publish_node_not_checked) are: CreateSnapshot goes on
        making a second snapshot and answering OK, csi-sanity's test fails, the
        finding goes to later work, and risk 12, Testing step 22 and that cost
        go.
```

## Rules

Each rule is an entry in a `yaml` block. Its keys:

- `name`: the name by which the rule is referenced:
  `rule_adr_<chapter>_<slug>`.
- `rule`: the rule itself.
- `mapping`: a small table, right after `rule`: one key per row, and what
  it means. A row with more than one column is itself a mapping, with the
  column names as keys. Optional.
- `desc`: the description of the rule: why it exists, and when it applies
  and when it does not.
- `example`: example of correct usage of the rule. Optional.
- `wrong`: a bad example: what the rule rules out. Optional.
- any other key, such as `parts` or `areas`, for data that only that rule
  has.

A short value stands on the line of its key; a longer one, or one that YAML would not take as plain text, such as one that begins with a quotation mark, is a `|` block.
A mapping holds definitions; a rule stated inside a definition has no `desc` of its own.

### One problem, one record, one at a time

```yaml
- name: rule_adr_scope_one_problem_per_record
  rule: One problem per record. The problem is the unit, not the decision.
  desc: |
    a problem may need several decisions, and they make sense only
    together.
  example: |
    supporting a new API version needs the move to it, the reply types
    that match it and a client that is correct against it; none solves
    the problem alone, so they are one record: its Options weigh the
    move, and its questions decide the reply types and, as the evidence
    dictates, the client.
  wrong: a record per decision, each waiting on the others.

- name: rule_adr_scope_next_record_after_previous_is_implemented
  rule: |
    Records are not piled up: a record is implemented after it is
    accepted, and the next record, about the next problem, is written
    after that.
  desc: |
    a record describes the current code, so one written before the
    previous record is implemented describes code that is about to change.
  wrong: |
    several proposed records waiting on each other, which is a sign that
    the problem was cut in the wrong place.

- name: rule_adr_scope_editorial_choice_gets_no_record
  rule: |
    An editorial choice gets no record; it is one entry in a record's
    Tactical decisions.
  desc: |
    a record is for a problem, and a choice of tense or of where release
    notes live has no problem behind it.
  example: |
    where the changelog lives, decided as a numbered question of the
    record that first needed it.
  wrong: a record whose problem statement is a preference.

- name: rule_adr_scope_limits_stated_in_options_and_decision
  rule: |
    The Problem statement defines the challenge.
    It is concise and minimal; it includes a limit of scope, time or complexity only where that limit is a critical aspect of the problem.
    The Options considered section weighs the strategies meant to address the problem.
    Depending on the complexity of the problem, it may, and often will, limit the scope.
    It may list the directions or approaches that will not be taken, and the reasons for leaving them.
    The Decision section formalises and confirms one of the options considered.
  desc: |
    The Problem statement aims to be as minimal as possible.
    The problem it defines might be addressed in several ways.
    These approaches may differ in technology, time, the components affected and so on.
    An overcrowded Problem statement confuses the reader and the agent.
    To keep a record clear and straightforward, the aspects of scope are laid out in Options considered, unless the author states explicitly that a feature or a bug has to be addressed within a given time or with given resources.
    A problem may touch several components, and its implementation may stretch over a significant amount of time.
    In such cases, deciding which approach is best is part of the Options considered and Decision sections.
  example: |
        ## Problem statement
        [Problem_statement](#problem-statement)
        
        The plugin uses JovianDSS REST API v3, which is deprecated, through a client
        that follows documentation and assumptions rather than what the appliance
        serves, and it pages its CSI lists in a way that crashes the controller or
        returns entries twice or never. It has to use API v4 through a client that
        complies with the API as served, down to the way the appliance pages its
        lists.
        
        ...
        
        ## Options considered
        [Options_considered](#options-considered)
        ...                
        How far it reaches: the move itself changes the paths of `pkg/rest`, the
        documentation and the changelog; the driver, the controller and the node
        stay as they are ([Stage 1](#stage-1-move-to-api-v4)).
        ...
         
  wrong: |
        ## Problem statement
        [Problem_statement](#problem-statement)
        The plugin uses JovianDSS REST API v3, which is deprecated, through a client
        that follows documentation and assumptions rather than what the appliance
        serves, and it pages its CSI lists in a way that crashes the controller or
        returns entries twice or never. It has to use API v4 through a client that
        complies with the API as served, down to the way the appliance pages its
        lists. JovianDSS 2 will not be supported within this iteration.

        The redundant part: `JovianDSS 2 will not be supported within this iteration.`
```

### File name and status

```yaml
- name: rule_adr_record_file_named_by_number_and_problem
  rule: |
    A record is named `NNNN-<problem-slug>.md`: a sequence number for
    order, then the problem it answers. Its title line is
    `# NNNN — <problem>`.
  desc: |
    the name says the problem, not the decision, so a proposed record may
    change its decision without changing its name, and a later record
    that supersedes it about the same problem sorts next to it.
  example: |
    a record that answers "support API vN on product line X" is
    `NNNN-api-vN-support-x.md`; its decision, whatever it becomes, is the
    bold paragraph of its Decision section.
  wrong: a name that says the decision, wrong the day the decision changes.

- name: rule_adr_record_number_never_reused
  rule: |
    Numbers are never reused. The sequence of this folder starts at 0002;
    0001 is not used, since design 0001 in `docs/design/` is a
    predecessor of these records.
  desc: |
    a number cited anywhere must keep pointing at the same record, and a
    superseded record keeps its text and its number. Record 0002 keeps
    the number of design 0002, which it reworks.

- name: rule_adr_record_status_one_word_from_mapping
  rule: The status is one word from this mapping, with a link when Superseded.
  mapping:
    Proposed: under discussion; the text may still change
    Accepted: signed off by the approver; from then on the text is frozen
    Superseded: |
      replaced by a later record, which the status line links; the text
      stays as it was
    Retired: |
      the decision no longer applies and nothing replaces it; the text stays
  desc: |
    a reader must know whether the text can still change and what to read
    instead.

- name: rule_adr_record_decision_and_acceptance_dates_in_metadata
  rule: |
    The date a decision was taken and the date the record was accepted
    are different things, and both go in Metadata.
  desc: |
    the decision governs the work from its own date; acceptance freezes
    the text.
```

### How the text is organised

```yaml
- name: rule_adr_text_claim_first_then_explanation_then_data
  rule: |
    A block that makes a claim starts with it, as one bold sentence or as
    the heading; then the explanation, in a few plain sentences; then the
    data and the references, as a short table or a labelled line.
  desc: |
    a reader who trusts the claim stops after the first sentence; a
    reader who doubts it finds the evidence in the same place every time.
  example: |
    "**The hand-written reply types fail on every version in the same
    way.**", then the sentences that explain it, then a last line that
    links the catalogue with the full detail.
  wrong: a table first, and the claim it supports after it.

- name: rule_adr_text_each_fact_once
  rule: |
    Each fact once, at one place; when two sections start to say the same
    thing, one of them links to the other.
  desc: a fact stated twice drifts into two facts.
  example: |
    Options carry the alternatives and their price; What changes carries
    the mechanism; the Appendix carries the catalogue; Context carries
    the claims and links to the catalogue; the Problem statement says the
    problem and leaves the evidence to Context; Tactical decisions
    indexes the decisions and does not restate their arguments.

- name: rule_adr_text_plain_language_jargon_in_terms
  rule: |
    Plain language. Jargon is explained once: in Terms, or in a sentence of
    its own before its first use.
  desc: a reader from outside the project must be able to follow the argument.

- name: rule_adr_text_no_history_no_dates_in_body
  rule: No history and no dates in the body.
  desc: |
    the body describes the current code and what the record changes;
    dates belong to Metadata and Advice, where a reader looks for them.
  wrong: |
    "on the day the evidence came in we decided" in Context.
  exception: |
    the aspects Found by and Supersedes, which say when a fault was found
    and when a name was replaced.

- name: rule_adr_text_mood_imperative_conditional_present
  rule: |
    The mood rule. The record describes the changes it makes in the
    imperative mood, as a commit message of the Linux kernel does. What
    would follow from them, as in Consequences and Risks, is in the
    conditional. Facts about the current code and the evidence are in the
    present tense.
  desc: |
    the kernel's guide to submitting patches asks to "describe your
    changes in imperative mood, as if you are giving orders to the
    codebase to change its behaviour". An order reads the same before and
    after the work is merged, so the text, frozen at acceptance, stays
    true; the present tense of the facts is about the commit named in
    Metadata.
  example: |
    "make `getResourcesList` read the list once on every call"; "send
    `per_page=100` on every list request".
  wrong: |
    "`getResourcesList` would read the list once", "this commit makes
    `getResourcesList` read the list once" or "I changed
    `getResourcesList` to read the list once"; nor an order rewritten as
    "does" once the work is merged.

- name: rule_adr_text_tense_present_past_no_future
  rule: |
    The tense rule: what is, in the present; what happened, in the past;
    nothing in the future. A change, and what would follow from it, take
    the mood rule's imperative and conditional.
  mapping:
    "the current code, the evidence and what it shows":
      tense: present
      example: |
        "the driver cuts the list at `max_entries` before the controller
        skips anything"
    "a decision as it stands":
      tense: present
      example: |
        "the plugin takes TLS 1.2 or higher"
    "a condition that has to hold: What must hold, a Testing step, a rule":
      tense: present
      example: |
        "a GET answered 204 is sent again after `retrydelay`"
    "what happened at one time: a run, a recording, a check, a review":
      tense: past
      example: |
        "129 characters were recorded accepted, 150 refused"
  desc: |
    the text is read before and after the work is merged. The present
    stays true of the commit named in Metadata and of the conditions the
    work has to meet, and the past of a run or a check once it has
    happened; "will" is true only until the work is merged.
  wrong: |
    "the plugin will send `per_page=100`"; "the driver cut the list at
    `max_entries`" for today's code; "a GET answered 204 was sent again"
    in What must hold.

- name: rule_adr_text_record_calls_itself_this_document
  rule: |
    The record calls itself "this document", never "this design" or "this
    record".
  desc: |
    the text reads the same whether the reader came for the design or for
    the decision.

- name: rule_adr_text_reference_forms_for_code_sections_and_findings
  rule: |
    References: code as `file:line` of the commit named in Metadata, as a
    relative link where a link helps; sections as links to their anchor;
    the findings of another repository by their number there.
  desc: |
    a link can be checked and is followed by a click; another
    repository's findings keep the numbers that repository gave them.

- name: rule_adr_text_no_test_environment_details_no_secrets
  rule: No test-environment details and no secrets in a record.
  desc: |
    machine names, pool names and addresses change with the lab and
    belong to the testing repository, which holds them; a secret in a
    document is a leak.
  example: |
    "the lab appliance", not its address.
  wrong: a pool name in a Testing step.
```

### Names, not IDs

```yaml
- name: rule_adr_names_entries_named_not_numbered
  rule: |
    Findings, known issues out of scope, gaps, compliance rules,
    architectural options, implementation items, code segments and tactical
    decisions are named `<kind>_<area>_<slug>`, not numbered. A tactical
    decision also keeps the number of its question.
  desc: |
    a human reader has to keep track of what is referenced. A name says
    what the thing is; a letter and a number say nothing, are hard to
    remember and get confused with each other. A name never changes; a
    number is a position in a list that grows.
  example: |
    `gap_jdss_rest_empty_body_on_get_delete`,
    `bug_rest_v4_pools_pool_get_iostats_type_mismatch`,
    `rule_rest_reply_types_decode`,
    `impl_plugin_driver_validate_names_and_ids`.
  wrong: |
    the letter-and-number IDs of the reviews, F8, C3, G5, A11, which are
    mapped to names (below); an option called `Option A1` or `Option B`.

- name: rule_adr_names_kind_comes_first
  rule: |
    The kind comes first and says what is named: a finding, a known issue
    out of scope, a gap, a rule, an architectural option, an implementation
    item or a code segment.
  mapping:
    bug:
      names: behaviour of the code that is wrong
      heading: Appendix, Bugs
    crash:
      names: a panic the code can reach
      heading: Appendix, Crashes
    dataloss:
      names: a wrong result that loses or corrupts data
      heading: Appendix, Data loss
    security:
      names: a finding of the security review
      heading: Appendix, Security findings
    kisoofs:
      names: |
        a known issue out of scope: something wrong that the record found
        and decided not to address
      heading: Appendix, Known issues out of scope
    gap:
      names: |
        evidence that is missing: a case no recording shows
      heading: Appendix, Evidence gaps
    rule:
      names: a compliance rule the code is checked against
      heading: Appendix, What "compliant" means
    aopt:
      names: |
        an architectural option: a way the problem could be solved
      heading: Options considered
    impl:
      names: |
        an implementation item: a change the record delivers, which
        implements the decision
      heading: What changes, under its stage or its commit
    diff:
      names: |
        a code segment: the diff of an architectural option or of an
        implementation item
      heading: Appendix, Code segments
    td:
      names: |
        a tactical decision: an answered question, with its answer
      heading: Tactical concerns, Tactical decisions, after its number
  desc: |
    a reader knows from the first word whether the entry describes what
    is or prescribes what is done.
  definitions: |
    `bug`, `crash`, `dataloss` and `security` are findings: they describe
    what is, and their aspects say where, what happens, the evidence, who
    found them, and which implementation item, stage or commit they are
    assigned to ([Appendix](#appendix)). A known issue out of scope
    describes what is, as a finding does, and its aspects say why the
    record leaves it and who takes it. A gap says what no source shows,
    and its field table why that matters and what the attempts to close
    it showed. A rule says what must hold. An architectural option says
    how the problem could be solved. An implementation item says what is
    done, whatever its form: a repair, a new file, a tool, a setting. A
    code segment shows the code of an option or of an item, as a diff.

- name: rule_adr_names_area_second_and_character_set
  rule: |
    Then the area. The whole name is lower-case letters, digits and
    underscores only.
  desc: |
    the area tells a reader which system the name belongs to before the
    slug is read, and the character set makes the name its own anchor.
  areas: |
    `jdss_rest` (what the appliance's REST API does), `plugin_rest`
    (`pkg/rest`), `rest` (the API as the contract between the two: the
    compliance rules, and what fails to comply with the spec), `csi` (the
    CSI specification as the contract between the CO and the plugin: its
    compliance rules), `plugin_driver`, `plugin_ctrl`, `plugin_node`, `plugin_cli`, `plugin`
    (several packages), `lab`, `spec`, `docs`, `adr` (the rules of this
    file), `build`. A new concern adds a new area word; nothing existing
    changes.

- name: rule_adr_names_slug_object_first_and_precise
  rule: |
    Then the slug, given with care: it catches the essence of the finding
    or the item, object first, precisely enough that no later item can be
    confused with it, and is no longer than that takes.
  desc: |
    a name is read by a human who must know what it refers to without
    looking it up, and it is never changed, so a vague name blocks every
    later name near it.
  example: |
    for a REST call, the API version, the path with its placeholders as
    words, the method, then what is wrong:
    `bug_rest_v4_pools_pool_nas_volumes_dataset_get_fail_to_comply_with_api_spec`.
    For an object, the object first: `volume_rollback`.
  wrong: |
    `bug_plugin_rest_nas_volume_keys_never_match`, a symptom in the code
    that could belong to several endpoints and versions;
    `rollback_volume`, the object not first.

- name: rule_adr_names_item_and_finding_name_each_other
  rule: |
    An implementation item names the findings it closes and the rules it
    meets, and a finding names the item, stage or commit it is assigned
    to.
  desc: a reader goes from a finding to its fix and back.

- name: rule_adr_names_named_entry_has_heading
  rule: |
    Each thing the record describes under a name has a `####` heading, the
    reference point that the rest of the record and other documents link to:
    in the Appendix for findings and known issues out of scope, each with
    its aspects under `#####` headings, and for gaps and rules, each with a
    field table; in Options considered for architectural options and in
    What changes for implementation items, both prose; in the Appendix,
    under Code segments, for code segments, each with its diff. A tactical
    decision has its heading in Tactical decisions: the question number, then the
    name in code font, `` #### 3 `td_<area>_<slug>` ``. Its anchor is the
    two joined, `#3-td_<area>_<slug>`.
  desc: |
    the heading is its own anchor and a single word, so `*` in vim and a
    link on GitHub both reach it; such headings need no self-anchor line
    and are not listed in the Table of Contents. A tactical decision's
    heading starts with the number, so that the question keeps its number
    where the reader looks for it.

- name: rule_adr_names_name_is_link_or_code_font
  rule: |
    A name is a link, `[name](#name)`, wherever it is mentioned. A name of
    another record links to its heading there,
    `[name](NNNN-<slug>.md#name)`, and is listed under Imported names. A
    name that has no heading in any record is written in code font without
    a link.
  desc: |
    a link is checked, every linked name has a heading, and code font
    marks a name that is described only in a review or the tracker.
  wrong: a bare name in prose.

- name: rule_adr_names_no_ranges_of_names
  rule: |
    Names have no order: list them, or name the group and link the
    section that holds it.
  desc: a range of names tells a reader nothing.
  example: |
    "the stage 4 items", "the first eight gaps under Evidence gaps".
  wrong: |
    "`bug_a` to `bug_b`".

- name: rule_adr_names_unique_across_records
  rule: |
    A name is unique across the records of the project: no two records
    define it, and a name that an entry supersedes is never used again.
    A new name is checked against the name headings and the Supersedes
    aspects of every record under `docs/adr/`.
  desc: |
    a name cited in a test plan, an issue or a commit message leads to one
    heading, which a search of `docs/adr/` finds; no list outside the
    records is kept in step with them.
  supersedes: |
    `rule_adr_names_registry_maps_old_ids_and_registers_names`, which kept
    the names of every record in a registry of names, until 2026-12-21.
  exception: |
    until 2026-12-21 the records registered their names in the registry
    of names, the folder `issues/` of pve-testing. The registry keeps what
    it holds and takes no new names, and a new name is checked against it
    as well. A record written before that day keeps its registry rows
    and its section Relationship to other designs until it is revised.

- name: rule_adr_names_imported_by_list_in_record
  rule: |
    A record that uses a name of another record lists it under Imported
    names, in Related documents, below the number and the title of the
    record that defines it. The older letter-and-number IDs that a record
    cites are mapped in its ID sources table, and a finding's Found by
    aspect gives the ID it had in its review.
  desc: |
    the reviews are not rewritten; what a record takes from others stands
    in one place, and a check finds each imported name in its record.

- name: rule_adr_names_name_never_changed_once_referenced
  rule: |
    A name is chosen once and never changed after it is referenced; a
    changed understanding gets a new name, and the entry with the new name
    gives the old one in its Supersedes aspect.
  desc: a name is cited from documents that are not rewritten.
  wrong: a rename to a better slug.
  exception: |
    the kind was `work` until 2026-11-11 and became `impl` before any
    document outside the record used the names; on 2026-11-12, when the
    slug rule above was expanded, 38 names were given new names under it,
    each with its old row marked superseded in the registry.

- name: rule_adr_names_numbers_that_identify_are_never_renumbered
  rule: |
    Numbers stay where they identify an entry: risks, questions, testing
    steps, stages, key observations. They are never renumbered once
    referenced; new entries are appended. Numbers that rank or place,
    tables and priorities, follow the position (see
    [Navigation](#navigation)): a priority added later takes its place in
    the order, the ones below it move down, and every "priority n"
    reference is rewritten in the same change.
  desc: |
    a reference such as "risk 9" or "question 27" keeps its meaning;
    "priority 2" means the second weight, which is the thing that
    changes.
  wrong: |
    renumbering to fill a missing number; a priority appended as number
    eight that weighs second.

- name: rule_adr_names_other_documents_numbering_cited_as_theirs
  rule: Another document's numbering is cited as that document's.
  desc: its numbers are its own and change with it.
  example: |
    a test suite's findings, a design's items, the testing repository's
    rows.

- name: rule_adr_names_list_with_missing_numbers_as_bullets
  rule: |
    A numbered list with missing numbers is written as a bullet list with
    the number inside the bold, `- **30. <question>?**`.
  desc: |
    a renderer takes an ordered list's numbers from its first item and
    renumbers the rest, so the numbers a reader saw would not be the ones
    written.
  example: |
    the open questions, once some are decided and moved to Tactical
    decisions.
  wrong: |
    `30.` as an ordered-list item, which renders with the number of its
    position: 24 for the third item of a list that starts at 22.
```

### Navigation

```yaml
- name: rule_adr_navigation_heading_followed_by_anchor_line
  rule: |
    Every `##` and `###` heading is followed by a line that links to that
    heading, with the heading's words joined by underscores, and the
    Table of Contents uses the same tokens.
  desc: |
    `*` in vim on the token jumps between the Table of Contents entry and
    its section; on GitHub the same token is a link.
  example: |
    `[Open_questions](#open-questions)`.

- name: rule_adr_navigation_every_table_numbered_except_field_tables
  rule: |
    Every table but a field table carries a number, whether the text
    refers to it or not.
  desc: |
    the List of Tables then shows every table, and citing a table later
    renumbers nothing; a field table is found by its heading.

- name: rule_adr_navigation_table_caption_and_numbering_by_appearance
  rule: |
    A table that carries a number has a caption
    `` **Table n — Title** · `tbl_tag` `` and appears in the List of
    Tables; numbering follows order of appearance, so a table inserted or
    removed renumbers those after it, and every "Table n" reference is
    updated in the same change.
  desc: |
    a reader finds a table by its number in the List of Tables.
  wrong: |
    a catalogue that became headings keeping its table number; it is no
    longer a table.

- name: rule_adr_navigation_heading_renamed_only_with_its_links
  rule: |
    A heading that something links to is renamed or moved only together
    with every link to it, in the same change.
  desc: a broken anchor fails silently on GitHub.
  wrong: a rename whose links are fixed in a later commit.
```

## References

A record refers by name to the things it describes: findings, known issues
out of scope, evidence gaps, compliance rules, architectural options,
implementation items, code segments, tactical decisions and tables. This
section describes each kind of name in one place. Each kind links the rules
that govern it, and those rules stay where they are.

Every name but a table's tag has the form `<kind>_<area>_<slug>`. The kind
says what is named. The area says which system it belongs to. The slug catches
its essence, object first ([Names, not IDs](#names-not-ids)). These rules hold
for every kind:

- A name has lower-case letters, digits and underscores only, so that it is
  its own anchor.
- A name is chosen once and never changed after it is referenced. A changed
  understanding gets a new name, and the entry with the new name gives the
  old one in its Supersedes aspect.
- A name is a link to its heading wherever it is mentioned. A name that has
  no heading in any record is written in code font, without a link.
- Names have no order. A record lists them, or names their group, and never
  gives a range of names.
- A name is unique across the records: no two records define it, and a
  superseded name is not used again.
- A name of another record is listed under Imported names, below the record
  that defines it ([Related documents](#related-documents)).

| Kind | Names | Heading |
|---|---|---|
| `bug` | behaviour of the code that is wrong | Appendix, Bugs |
| `crash` | a panic the code can reach | Appendix, Crashes |
| `dataloss` | a wrong result that loses or corrupts data | Appendix, Data loss |
| `security` | a finding of the security review | Appendix, Security findings |
| `kisoofs` | a known issue out of scope: something wrong that the record found and decided not to address | Appendix, Known issues out of scope |
| `gap` | evidence that is missing | Appendix, Evidence gaps |
| `rule` | a compliance rule the code is checked against | Appendix, What "compliant" means |
| `aopt` | an architectural option: a way the problem could be solved | Options considered |
| `impl` | an implementation item: a change the record delivers, which implements the decision | What changes, under its stage or its commit |
| `diff` | a code segment: the diff of an architectural option or of an implementation item | Appendix, Code segments |
| `td` | a tactical decision: an answered question, with its answer | Tactical concerns, Tactical decisions, after its number |
| `tbl` | a numbered table | the table's caption |

Each kind is described below: what it names, where its heading stands, its
form, what it links to, and the rules that govern it. An example follows each,
an entry as a record writes it.

### Findings: `bug_`, `crash_`, `dataloss_` and `security_`

A finding describes what is: a fault of the code. There are four kinds. A
`bug` is behaviour of the code that is wrong. A `crash` is a panic the code
can reach. A `dataloss` is a wrong result that loses or corrupts data. A
`security` finding comes from the security review.

Each finding has a `####` heading in the Appendix, in the part of its kind: a
`bug` under Bugs, a `crash` under Crashes, a `dataloss` under Data loss and a
`security` finding under Security findings. Each part is a `###` section of
the Appendix. The Appendix describes each finding once. The rest of the record
refers to it by its name.

Under its heading, a finding is described in subsections, one `#####` heading
per aspect, in this order: Where, What happens, Effect, Evidence, Found by and
Assigned to, then Supersedes where the entry replaces a name. Where gives the file, line and function, or the call, as a list
when there are several. What happens gives the fault, in the present tense.
Effect says what a user or a caller sees, where that is not plain from the
fault. Evidence names what shows the fault: a recording, a live run, a code
reading, or another document's finding. Found by says who found the fault,
when and how. Assigned to says who takes the finding. Each part opens with one
or two sentences on what its entries have in common.

An aspect holds what the fault needs: sentences, a list, a table, a code
excerpt or a diagram. A fault that runs through several functions gets a call
graph, a Mermaid `flowchart` with one node per function. A fault that runs
between processes or hosts, such as the plugin, jdssc and the appliance, gets
a `sequenceDiagram`. A sentence before a diagram says what it shows, and the
text states the fault without it. A fault with several paths or causes splits
What happens under `######` headings, one per path. A part may also name the
parts of a fault in its own words, as `######` headings that are the same in
every entry of the part. A short fault takes a sentence or two per aspect.

The aspect headings repeat in every entry, so GitHub numbers their anchors by
position, and an anchor moves when an entry is added. A link goes to the
entry's name, never to an aspect. A record written before 2026-12-18 keeps its
field tables until it is revised.

Found by names who found the fault first: a person, a review, another record
or an AI model. A model is named with its name and its model ID, such as
Claude Opus 5.5 (`claude-opus-5-5`), and as a subagent where it was one. The
aspect gives the date, the method, such as a code reading, a scan or a live
run, and the document that records the finding, as a link. Where the source
does not name who found it, the aspect says so. Where several found the fault,
it names the first, then those who found more of it. Found by stays when a
finding becomes a known issue. Evidence says what shows the fault; Found by
says where the knowledge of it comes from.

Supersedes gives, in code font, the name that the entry replaces, with the
date and why the understanding changed. A name that two entries replace
together stands in both. The superseded name is written nowhere else in the
record, and no record uses it again
([Names, not IDs](#names-not-ids)).

Assigned to links the implementation item, stage or commit of the record that
takes the finding. While a question of the record still decides whether the
record takes it, the aspect says "not assigned" and links that question. A
finding that the record decides not to address becomes a known issue out of
scope, described under `kisoofs_` below. The aspect says who has the finding,
not that it is fixed, so it stays true before and after the work. The
implementation item names the finding in return, so a reader goes from the
fault to its fix and back. A Testing step may name the finding it comes from.

The rules behind this are under [Names, not IDs](#names-not-ids) and
[Appendix](#appendix).

#### Example

A `bug` whose fault runs between the request loop of a REST client and the
appliance. What happens draws the path as a sequence diagram. Found by names
the review that found the fault first, and the model that found it again.

````markdown
#### bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure

##### Where

- The hook `_handle_500`, [rest_proxy.py:294–322](../../jdssc/jdssc/jovian_common/rest_proxy.py#L294-L322).
- The catch-all of the request loop, [rest_proxy.py:197–201](../../jdssc/jdssc/jovian_common/rest_proxy.py#L197-L201).

##### What happens

The hook raises `JDSSOSException` inside the send.
The loop takes it as a failed send and goes on with the next host.
Once every round is spent, it raises `JDSSCommunicationFailure`.
An OS error without `errno` raises `KeyError` in the hook, with the same result.
The diagram shows a request whose every attempt meets an OS error reply.

```mermaid
sequenceDiagram
    participant C as REST call in rest.py
    participant R as request, the loop of the proxy
    participant S as _send and the hook _handle_500
    participant A as Appliance
    C->>R: request
    loop each of 17 rounds, by default
        loop each host
            R->>S: send to the host
            S->>A: the request
            A-->>S: 500, class ScstAdminError
            S--xR: the hook raises JDSSOSException
            Note over R: the catch-all takes it as a failed send, and goes on with the next host
        end
        Note over R: sleeps 3 seconds
    end
    R--xC: raises JDSSCommunicationFailure
```

##### Effect

The caller sees a communication failure in place of the appliance's message.

##### Evidence

Code reading, and a run with a fake connection ([Measurements](#measurements)).
In that run, every call answered with `ScstAdminError` raised `JDSSCommunicationFailure`.
No recording shows either class ([gap_jdss_rest_os_error_reply_classes](#gap_jdss_rest_os_error_reply_classes)).

##### Found by

The full code review of v1.0.0, dated 2026-07-28, found it as [D1](../issues/code-review-v1.0.0-full.md#d1-high--transport-retriesmasks-genuine-storage-errors).
The review does not name who ran it, or which model.
Claude Opus 5.5 (`claude-opus-5-5`) found it again on 2026-12-17, in its scan of every REST call.

##### Assigned to

[impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends](#impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends), stage 2.
````

### `kisoofs_`

A known issue out of scope names something wrong that the record found and
decided not to address. It may be a fault of the code, a fault of a system the
code depends on, or behaviour that the record keeps on purpose. The record
keeps it so that what was learned is not lost, and so that a reader sees that
the issue is known and left, not overlooked.

Each known issue out of scope has a `####` heading in the Appendix, under
Known issues out of scope. Under it stand the aspects of a finding, each under
a `#####` heading, with Why out of scope and Left to in place of Assigned to:
Where, What happens, Effect, Evidence, Found by, Why out of scope and Left to,
then Supersedes where the issue replaces a name.
Why out of scope gives the reason, and links the decision, question or option
that leaves the issue.
Left to names who takes it: a Future work subsection of the record, another
record or design, an issue file or a tracker entry, or "nobody" with the
reason. The part opens with one or two sentences on what its entries have in
common.

An issue becomes a known issue out of scope only through a decision. While a
question still decides it, it stays a finding whose Assigned to aspect names
the question. Once the record decides not to address it, it gets a `kisoofs_`
name, whose Supersedes aspect gives the finding's name. A known issue that
the record later takes becomes a finding again, under a new name, in the same
way.

A Future work subsection that keeps what the next record needs links the
known issue, and does not describe the fault again. A risk or a Testing step
that meets a known issue links it.

The rules behind this are under [Names, not IDs](#names-not-ids) and
[Appendix](#appendix).

#### Example

A fault found next to the work and left to a later record. Why out of scope
says why it lies outside the problem, and Left to links the Future work that
keeps it.

```markdown
#### kisoofs_plugin_jdssc_rest_success_reply_without_expected_data_key_raises_key_error

##### Where

- `is_target_lun`, [rest.py:923](../../jdssc/jdssc/jovian_common/rest.py#L923)
- `get_snapshots`, [rest.py:1237](../../jdssc/jdssc/jovian_common/rest.py#L1237)
- `get_snapshots_page`, [rest.py:1433](../../jdssc/jdssc/jovian_common/rest.py#L1433)
- `get_volume_snapshots_page`, [rest.py:1479](../../jdssc/jdssc/jovian_common/rest.py#L1479)
- `get_nas_volume_snapshots_page`, [rest.py:1533](../../jdssc/jdssc/jovian_common/rest.py#L1533)
- `get_shares_page`, [rest.py:2121](../../jdssc/jdssc/jovian_common/rest.py#L2121)
- `get_targets_page`, [rest.py:2140](../../jdssc/jdssc/jovian_common/rest.py#L2140)

##### What happens

Each reads `entries` or `lun` of `data` without checking it, and raises `KeyError` when the key is missing.

##### Effect

A success reply of another shape ends in a Python error.

##### Evidence

A synthetic 200 reply with an empty object in `data` produced `KeyError` when a call read a missing key. [Measurements](#measurements)
Both appliance releases returned another shape for the target list, with an array as the value of `data`. [JovianDSS 1](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/san/iscsi/targets/GET-doc#L9-L12), [JovianDSS 2](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss2/v4/d/pools/+poolname+/san/iscsi/targets/GET-doc#L7-L9)
On JovianDSS 1 no query key changed that, `page` and `per_page` included.
`get_targets_page` cannot read `entries` of an array, and raises `TypeError` for it.
Its only caller is `_list_targets`, which the driver does not use. [driver.py:1674–1696](../../jdssc/jdssc/jovian_common/driver.py#L1674-L1696), [driver.py:1698–1702](../../jdssc/jdssc/jovian_common/driver.py#L1698-L1702)
For the other six calls, no recording shows such a reply.

##### Found by

Claude Opus 5.5 (`claude-opus-5-5`), on 2026-12-17, in a scan that answered every REST call with code 200 and data without `entries` or `lun`.
The user asked for the scan.

##### Why out of scope

This document treats error replies, and these are success replies ([Options considered](#options-considered)).

##### Left to

[Future work: success replies without the expected data](#future-work-success-replies-without-the-expected-data).

##### Supersedes

`bug_plugin_jdssc_rest_success_reply_without_expected_data_key_raises_key_error`, a bug until 2026-12-18, when this document left success replies out of scope.
```

### `gap_`

A gap names evidence that is missing. It is one of two kinds: a request that
the code sends differently from the evidence, or a situation that no source
has recorded. A gap says what no source shows.

Each gap has a `####` heading in the Appendix, under Evidence gaps. Its field
table holds four fields. Kind is one of the two above. What differs, for a
request, or Situation, for a situation, says what is missing. Why it matters
says what depends on it, or names the code that does. Result says what the
attempts to close the gap showed, and the finding it became, if any. After the
gaps, the part says what those attempts covered, and how the rest would be
closed.

A Testing step may name the gap it comes from, and a gap that became a finding
links it in Result.

The rules behind this are under [Names, not IDs](#names-not-ids) and
[Appendix](#appendix).

#### Example

A situation never recorded. Why it matters names what rests on it, and Result
says why it is still open and who closes it.

```markdown
#### gap_lab_node_with_storage_api_v17

| | |
|---|---|
| Kind | a situation never recorded |
| Situation | either plugin on a node that runs libpve-storage-perl 9.1.17 or later |
| Why it matters | every finding of [Version 17 in the current code](#version-17-in-the-current-code) shows only there, and so do Testing steps 2 to 11 and 13, and the newer node of step 12 |
| Result | not run. When the lab was read, its nodes ran libpve-storage-perl 9.1.16 ([Measurements](#measurements)). The user upgrades them ([question 9](#9-td_lab_pve_91_cluster_upgraded_for_testing)) |
```

### `rule_`

A rule names a requirement that the code is checked against. It says what must
hold, not what the code does.

Each rule has a `####` heading in the Appendix, under What "compliant" means.
Its field table has two fields. Requirement says what must hold. Checked
against names the source or the tool that shows it. Where a record checks the
code against its rules, the Compliance matrix in the Appendix shows where the
code stands on each rule. It is a numbered table with one row per checked
unit, such as a call, and a second with one row per rule.

An implementation item names the rules it meets. A Testing step may name the
rule it comes from.

The rules of this document use the same kind, with the area `adr`. They are
not headings. They are entries of the form described under [Rules](#rules),
such as `rule_adr_names_kind_comes_first`.

The rules behind this are under [Names, not IDs](#names-not-ids) and
[Appendix](#appendix).

#### Example

A requirement taken from the change log of an API, and checked against it.

```markdown
#### rule_pve_api_v17_every_guest_volume_type_handled

| | |
|---|---|
| Requirement | every place that reads a type from `parse_volname` treats `images`, `vm-vol`, `vm-state` and `ct-vol` alike. This holds for the plugin's own parser and for an inherited one |
| Checked against | the `ApiChangeLog`, version 17, the volume types |
```

### `aopt_`

An architectural option names a way the problem could be solved, at the
architectural and strategic level. The options are what the Decision chooses
between.

Each option has a `####` heading in Options considered. Where the problem has
parts that are decided apart, the options come in groups, one group per part.
Each group has a `###` heading, `Group n: <part>`, with its self-anchor line
and its entry in the Table of Contents, and opens with a sentence on the part
it decides. A problem of one part has no group headings. The options of a
group exclude one another, and the text makes clear in which aspects. The
Decision names the option adopted in each group.

An option is prose. It shows its context and its strategy for the Problem
statement. It says which modules and systems it changes, and which it leaves
alone. It states its trade-offs against the priorities honestly, with its
disadvantages. It sketches the general direction and what sets it apart from
the other options. The detail of the change belongs in What changes. An option
set up to lose, or one without a disadvantage, is a bad sign. Where only one
option was considered, its text says so, explains why, and gives the price of
that option.

The rules behind this are under [Names, not IDs](#names-not-ids) and
[Options considered](#options-considered).

#### Example

The smallest option of a group. Its scope names what it changes and what it
leaves, and its trade-offs cite the priorities by number.

```markdown
#### aopt_plugin_api_v17_version_raised_only

**Raise the version, and fix only what that breaks.** Both plugins report 17.
The iSCSI plugin keeps answering `images`. The NFS plugin's snapshot path and
rollback diagnostic accept the types its inherited parser now answers. The
option changes the two `api()` functions, these two places in the NFS plugin
and a small helper. It leaves the iSCSI plugin's code paths, `plugindata`, the
properties and the dialog as they are.

Advantages: it is the smallest change, in three small commits (priority 4).
Nothing changes on the iSCSI plugin's code paths, so its storages behave as
today (priorities 1, 2).
Disadvantages: the iSCSI plugin's VM states stay listed as VM disks. No
storage can be restricted to a guest type. The two plugins report types
differently (priority 3). The dialog lists every option in one section
(priority 3). A property name that pve-storage takes later still leaves both
plugins out (priority 5).
```

### `impl_`

An implementation item names a change the record delivers, which implements
the decision. The change may take any form: a repair, a new file, a tool or a
setting. A decision governs only through the work, so each item is written
precisely enough that someone who took no part in the discussion can do it,
and a reviewer can tell when it is done.

Each item has a `####` heading in What changes. It stands under its stage, or
under the commit that has to come before stage 1. The stages give the commits
in order.

It opens with a sentence in bold that gives the change in the imperative mood.
Then it says why, how, and what must hold once it is done.
What must hold is what makes the item checkable: an item without it cannot be checked.
The mechanism is described in the item and nowhere else.
It isser should include code, diff, alorithm in mermaid format or reference one in Appendix under Code segments.
Its diff, where it has one, has a `diff_` heading in the Appendix, with a line under it that links back to the item; the item links the diff by its name ([`diff_`](#diff_)).
The unit tests that show the item works are the implementer's, not the record's.

An item names the findings it closes and the rules it meets. Each of those
findings names the item in its Assigned to aspect. A Testing step may name the
item it comes from.

A finding whose case the work of a stage already covers becomes an
implementation item of that stage, after the items that cover it. Such an item
says what must hold, and may add no code of its own. It gives the finding's
name under a `##### Supersedes` heading at its end, as a finding gives the
name it replaces
([Findings](#findings-bug_-crash_-dataloss_-and-security_)).

The rules behind this are under [Names, not IDs](#names-not-ids),
[What changes](#what-changes), [Appendix](#appendix) and
[Skeleton](#skeleton).

#### Example

A one-line change of code. The item gives the places, the order against the
other items, the finding it closes, the rule it meets, the link to its code
segment, and what must hold.

```markdown
#### impl_plugin_api_version_17_reported

**Raise the highest version both plugins answer to 17.** Set
`$supported_apiver_max` to 17 in both `api()` functions
([`:113`](../../OpenEJovianDSSPlugin.pm#L113),
[`OpenEJovianDSSNFSPlugin.pm:57`](../../OpenEJovianDSSNFSPlugin.pm#L57)). Keep
the lowest at 9 ([question 8](#8-td_plugin_api_lowest_version_9_kept)). Keep
the rule as well: answer the pve-storage version where it is in range, and the
highest version otherwise. This item comes after stage 1, which makes every
place accept the types that version 17 brings. `PVE::Storage::APIVER` is fixed
when the plugin compiles, so a unit test sees one version per process
([`tests/api_compat_test.pl:110-126`](../../tests/api_compat_test.pl#L110-L126)).
Closes
[bug_plugin_api_reports_15_on_api_v17_host](#bug_plugin_api_reports_15_on_api_v17_host).
Meets
[rule_pve_api_version_reported_is_host_version_within_supported_range](#rule_pve_api_version_reported_is_host_version_within_supported_range).
Its diff is
[diff_plugin_api_version_17_reported](#diff_plugin_api_version_17_reported).
What must hold: both
plugins answer 17 on pve-storage 9.1.17 and later, and 16 on 9.1.12 to 9.1.16.
Below that they answer the pve-storage version. On a later version they answer
17, as long as pve-storage still accepts it.
```

### `diff_`

A code segment names a piece of code that the record shows: the diff of an
architectural option, or of an implementation item. Its name is the name of
what it shows, with `diff` for the kind. The diff of
`aopt_plugin_jdssc_rest_error_object_completed_in_proxy` is
`diff_plugin_jdssc_rest_error_object_completed_in_proxy`, and the diff of an
`impl_` name is formed the same way. Where one entry has more than one diff,
or an option and an item share a slug, each name adds context words at the
end, such as `_loop` and `_loop_and_hook`.

Each code segment has a `####` heading in the Appendix, under Code segments.
The line under it links back, as `Diff of [aopt_…](#aopt_…)` or
`Diff of [impl_…](#impl_…)`, and says in a sentence or two what the code does
and on what code the diff applies. One fenced code block follows. The option or the
item links its diff by name.

The diff of an option shows the core of the change, with ten lines of context
above and below, so that a reader can compare the options. It applies alone
to the current code. The diff of an implementation item holds the item's
whole change.

The rules behind this are under [Names, not IDs](#names-not-ids) and
[Appendix](#appendix).

#### Example

The core of an option, as a diff with ten lines of context.

````markdown
#### diff_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop

Diff of [aopt_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop](#aopt_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop), an option of [Group 2](#group-2-the-error-of-the-os-error-hook).
A jdssc error leaves the loop before its catch-all.

```diff
--- a/jdssc/jdssc/jovian_common/rest_proxy.py
+++ b/jdssc/jdssc/jovian_common/rest_proxy.py
@@ -187,20 +187,23 @@
                 except requests.exceptions.ConnectionError as conerr:
                     LOG.debug("Connection error %(cerr)s", {'cerr': conerr})
                     self._next_host()
                     continue
 
                 except json.JSONDecodeError as decodeerr:
                     LOG.debug("Decode error %(derr)s", {'derr': decodeerr})
                     self._next_host()
                     continue
 
+                except jexc.JDSSException:
+                    raise
+
                 except Exception as gerr:
                     LOG.debug("Request sending Error %(gerr)s",
                               {'gerr': str(gerr)})
                     self._next_host()
                     continue
 
                 # LOG.debug("Geting %(data)s from %(t)s to %(addr)s",
                 #          {'data': out, 't': request_method, 'addr': addr})
 
                 # JovianDSS under heavy load can answer a GET with a
```
````

### `td_`

A tactical decision names a question that was answered, with its answer. The
questions hold what the author cannot settle from the code and the evidence,
and what a human has to explain or decide. They may be about what the system
does, about the record itself, or about how the work is delivered.

A question starts in Open questions, under Tactical concerns. There it has no
name yet. It is a bullet with its number in bold. It holds what is asked, why
it is still open, and the choices it is between, but nothing of its answer.
Once answered, it moves to Tactical decisions with its number kept. Its
heading starts with that number, then the name in code font:
`` #### 3 `td_<area>_<slug>` ``. Its anchor is the two joined,
`#3-td_<area>_<slug>`. No question number appears twice.

A tactical decision has the fields of the [Skeleton](#skeleton): Question,
Choices where there were some, Decision, Original decision where the decision
came through an agent, Decided by, and References. References links the
section that argues the decision, and the code blocks or other assets that
relate to it. The entry keeps who decided what, so that a decision is neither
taken for a fact nor reopened by accident. It indexes the decision and does
not restate its argument.

The rules behind this are under [Names, not IDs](#names-not-ids) and
[Tactical concerns](#tactical-concerns).

#### Example

A question raised by a review and answered by the user through an agent.
Original decision quotes the user's words, and Decision gives what follows
from them.

```markdown
#### 26 `td_plugin_ssl_cert_verify_default_1`

**Question**
Should `ssl_cert_verify` get the default 1, so that the add dialog keeps an
unticked box?

**Choices**

- give `ssl_cert_verify` the default `1` in stage 3: an unticked box in the
  add dialog is stored as `ssl_cert_verify 0`, and a storage without the
  option behaves as today;
- leave it without a default: the add dialog drops an unticked box, and an
  operator cannot choose there not to verify a certificate.

**Decision**
Stage 3 gives `ssl_cert_verify` the default `1`, the value the code applies
when the option is unset (`OpenEJovianDSS/Common.pm:474-479`, `:1308-1311`;
jdssc `jdssc/jdssc/jovian_common/rest_proxy.py:95`). The add dialog then
stores an unticked box as `ssl_cert_verify 0`, where it dropped it before
(pve-manager `www/manager6/storage/CustomEdit.js:139-156`). Testing step 11
checks it.

**Original decision**
> 1 yes

**Decided by**
the user

**References**
[impl_plugin_web_ui_metadata_display_name_titles_advanced](#impl_plugin_web_ui_metadata_display_name_titles_advanced); Testing step 11
```

### `tbl_`

A table tag names a numbered table of the record. It has the form `tbl_<tag>`,
not `<kind>_<area>_<slug>`.

A table has no heading. Its tag stands in its caption,
`` **Table n — Title** · `tbl_tag` ``, on the line above the table. Every
table but a field table carries a number, whether the text refers to it or
not. A field table is found by the heading it stands under.

The numbers follow the order of appearance. A table inserted or removed
renumbers the tables after it, and every "Table n" reference is updated in the
same change. The text refers to a table as "Table n". The List of Tables lists
each numbered table with its tag and its title, so that a reader finds a table
by its number there.

The rules behind this are under [Navigation](#navigation) and
[List of Tables](#list-of-tables).

#### Example

A caption with its tag, and the table under it. The example shows its first
two rows.

```markdown
**Table 3 — Where the current code reads a volume type** · `tbl_volume_type_sites`

| Where | Today | If the place gets a new type and is not changed |
|---|---|---|
| [`OpenEJovianDSSPlugin.pm:420`](../../OpenEJovianDSSPlugin.pm#L420), `_path` | `images` gets the device of the LUN record, or the device the appliance names. Any other type gets `filesystem_path` | a VM disk resolves to a file path under the storage's `path` |
| [`:677`](../../OpenEJovianDSSPlugin.pm#L677), `volume_import` | refuses any type but `images` | the plugin refuses every offline migration into the storage |
<7 more rows, one per place>
```

## Maintaining a record

The rules below are entries of the form described under [Rules](#rules).
They follow the life of a record: it is changed while Proposed, checked
before a review, and frozen once Accepted.

```yaml
- name: rule_adr_maintenance_atomic_change_across_entire_document
  rule: |
    While a record is Proposed, its text changes freely. A change is made
    in every place of the record it touches, in the same change. The
    mapping lists what the common changes touch.
  mapping:
    a new finding: |
      a name that no record under `docs/adr/` holds, a heading in the
      Appendix, and links from where it matters
    a finding the record decides not to address: |
      a `kisoofs_` name with a heading under Known issues out of scope and
      the finding's name in its Supersedes aspect, the finding's heading
      removed, and every link to it changed
    a finding whose case the work of a stage already covers: |
      an `impl_` name with a heading in that stage, after the items that
      cover it, and the finding's name in its Supersedes aspect, the
      finding's heading removed, and every link to it changed
    a name of another record used: |
      its line under Imported names, below that record, and a link to its
      heading there
    a new question: |
      the next number; when decided, it moves to Tactical decisions with
      its number kept
    a new risk: the next number, at the end of the list
    a Testing step folded into another, or moved to the testing repository: |
      its number stays, with one line saying where it went
  desc: |
    a reviewer reads the whole text, so a change must not leave it broken
    anywhere.

- name: rule_adr_maintenance_checks_pass_before_review
  rule: |
    Before a record is given to a reviewer, its author checks it against
    the list below and corrects everything that fails.
  desc: |
    the reviewer's time goes to the content, not to what the checks find.
  not_checked: |
    the lines of a fenced code block, which are code and not text of the
    record.
  checks:
    links: |
      - every `](#anchor)` resolves to a heading;
      - every `##` and `###` heading has its anchor line under it, such as
        `[Tactical_decisions](#tactical-decisions)`;
      - every entry in the Table of Contents and the List of Tables
        matches a heading or a caption;
      - every "Table n" reference is within range;
      - every relative link points to a file that exists;
      - every Testing step names what it comes from: a finding, gap, rule,
        risk, question or implementation item;
      - no link points to the section it sits in. Exception: a section
        that numbers or catalogues its entries, where an entry is cited
        through the section's own anchor: Key observations, What changes,
        Risks, Testing, Open questions, Tactical decisions, the Appendix and its
        Evidence gaps.
    numbering: |
      - risks, steps, stages, key observations, priorities and tables are
        numbered without gaps or duplicates;
      - no question number appears twice, within or across the open list
        and Tactical decisions;
      - the open questions are bullets with the number in bold;
      - a question keeps its number when it moves to Tactical decisions.
    names: |
      - every name is unique, and every linked name has a heading;
      - no other record under `docs/adr/` has a heading with a name that
        the record defines, or gives it in a Supersedes aspect, and the
        registry of names, closed on 2026-12-21, does not hold it for
        another record;
      - every name of another record is listed under Imported names, each
        listed name is a heading of the record it stands below, and the
        text uses it;
      - a superseded name is written only in the Supersedes aspect of the
        entry that replaces it;
      - no letter-and-number ID remains outside the ID sources table and
        the citations of other documents' numbering.
    wording: |
      - none of these phrases: "design NNNN" or "ADR NNNN" with the
        record's own number, "this design", "this record", "this ADR",
        "the design" and "the design's" in upper or lower case (another
        design is cited as "design NNNN"), "earlier text", "earlier list"
        and "as listed above";
      - no sentence longer than sixty characters appears twice outside
        tables;
      - no "will" outside a quotation of someone's own words, such as an
        Original decision;
      - no horizontal rule.

- name: rule_adr_maintenance_accepted_record_is_frozen
  rule: |
    Once a record is Accepted, its text is not edited. A change of
    decision is a new record that supersedes this one, and the status
    line of this one links it. A later change of this format does not
    apply to an Accepted record: it keeps the format it was accepted in.
  desc: the frozen text is the history half of a record's value.
  wrong: an edit to an accepted record to improve its wording.
```

## Sections

A record has the sections below, in this order. The [Skeleton](#skeleton)
shows them empty. Most sections are described the same way. A sentence in
bold says what the section is. **Answers** gives the question of the reader
it answers. Then come **Why**, **Example** and **Not**, and for Metadata
**Parts**, the lines it is made of. The rules about what goes into a section
follow its description, each as an entry of its own. Problem statement,
Options considered and Tactical concerns are described in prose instead.
Testing is described in rule entries.

- **A record is one argument: the sections answer the reader's questions in
  the order they are asked, each resting on those before it and on the
  Appendix.**
  - **Why:** a reader who disagrees can find the step they disagree with, a
    fact, the order of the priorities or the price of an option, and see
    how the conclusion would shift. The discussion is then about that step
    and not about the whole record.
  - **Not:** a section filled in because the skeleton has it, which answers
    no question of the reader.
- **A `##` section with nothing to say is kept, with one sentence saying
  so.**
  - **Why:** a reader then knows the subject was considered.
  - **Not:** a `##` heading dropped because it was empty, which reads as an
    oversight.

### Table of Contents

- **The Table of Contents lists the `##` and `###` headings of the record
  in order, as underscore tokens.**
  - **Answers:** "how is this laid out, and where is the part I need?"
  - **Why:** a record is consulted as often as it is read through, and a
    token is one word, so `*` in vim reaches its section
    ([Navigation](#navigation)).

### List of Tables

- **The List of Tables lists the numbered tables with their `tbl_*` tags,
  in order of appearance.**
  - **Answers:** "which tables are there, and where?"
  - **Why:** the tables carry much of the data, and a reader looking for
    one finds it here without scrolling ([Navigation](#navigation)).

### Metadata

- **Metadata says when the decision was taken, who stands behind it and
  which commit its facts are true of.**
  - **Answers:** "what am I holding, and as of when?"
  - **Why:** every "today" and every line number in the body refers to one
    commit, and the decision was taken on one date; a reader has to know
    both before relying on either.
  - **Parts:**
    - `Date:` when the decision of the Decision section was taken and when
      the text was written, the question decisions being dated in Advice;
    - `Driver:`;
    - `Approver:`;
    - `Code:` the commit the line numbers refer to, called "the current
      code";
    - `Implementation:` where the work is described and how it is
      delivered;
    - `Accepted:` the date of acceptance, once accepted;
    - `Formerly:` the design the record absorbed, and when; only where it
      absorbed one.

### Status

- **Status is one word from the mapping in
  [File name and status](#file-name-and-status), with a link when
  Superseded.**
  - **Answers:** "can this text still change, and does its decision still
    govern?"
  - **Why:** it has a section of its own so that it is found at the same
    place in every record and changes in one line.

### Problem statement

The **Problem statement** defines
  - the problem or issue that the record addresses;
  - the goal the record has to reach;
  - the new feature or improvement the record introduces.

It must be succinct, clear and on topic.

**Answers**
  - what is wrong;
  - what is missing;
  - what change in the system's behaviour is wanted;
  - what the desired operation or capability looks like.

**Why**

It is the core section, which defines all the sections after it.
Every later section is written to answer the challenge it defines.
An AI agent and a human reader must be able to hold the whole of it in mind,
with a clear understanding of the matter the record addresses.

**Examples**
  - cluster prefix
    ```
    A JovianDSS pool is a storage resource that can be accessed by multiple
    Proxmox clusters simultaneously. Without isolation, every cluster's plugin
    instance queries the same `volumes list` endpoint and receives all volumes in
    the pool — including volumes owned by other clusters.

    The consequences:

    - **VM ID collision.** Both clusters may have a VM 100. Both create
      `v_vm-100-disk-0`. The `list_images` output on each cluster contains the
      other cluster's disk, making it appear as an unrecognised orphan.
    - **Accidental deletion.** `pvesm free` or `qm destroy --purge` on cluster A
      may find and delete a volume that belongs to cluster B.
    - **Naming collisions.** `find_free_diskname` scans existing volume names to
      pick the next free index. If cluster B's volumes are included in the scan,
      cluster A skips indices it does not own, wasting names and causing
      unnecessary retries.
    ```

  - api v4 compliance jdss1
    ```
    The plugin uses JovianDSS REST API v3, which is deprecated, through a client
    that follows documentation and assumptions rather than what the appliance
    serves, and it pages its CSI lists in a way that crashes the controller or
    returns entries twice or never. It has to use API v4 through a client that
    complies with the API as served, down to the way the appliance pages its
    lists.
    ```

**Wrong**
  - a list of answers to the questions above, a bullet or a bold sentence
    per question.
    That is wrong because it blurs the definitions, and the context becomes
    unclear.
  - a list of the tests that will prove success.
    A record is built around features and problems, not around passing
    particular tests.
  - a list of the issues the record leaves out.
    The Problem statement describes what the record is about; bringing in
    what the record does not touch only confuses the user or the agent.
    Where the scope has to be narrowed, that is done in the
    `Options considered` and `Decision` sections.
  - the Context repeated with its evidence.
    Saying the same thing twice is bad practice and should be avoided.
  - the instances of the problem, such as the calls that fail, where the
    problem itself is meant.

### Context

- **The Context section holds the facts the decision rests on, in
  subsections by subject: what exists today, what the evidence shows and
  what it does not show.**
  - **Answers:** "what do we know?"
  - **Why:** a decision is as good as the facts under it, so they are told
    in a way that a reader who does not live in this code can follow the
    rest of the record from there, and what is not known is said as
    plainly as what is: a gap passed over in silence comes back as a
    surprise in the lab.
  - **Not:** a tour of the code; a fact no later section uses; a finding
    described here and again in the Appendix.
- **The Context section ends with the subsection Key observations: the few
  conclusions the decision turns on, numbered.**
  - **Why:** Key observations is where the facts become the conclusions the
    options are argued from; a reader who accepts them should find the
    decision unsurprising.
  - **Not:** a key observation that no subsection supports.

### Priorities

- **The Priorities section lists the project values that weigh on the
  record, in the order they weigh there, each with a sentence where it needs
  one. The values are the project's, and they are stable. The priorities are
  the record's order among them. The options cite them by number, and the
  number is the rank ([Names, not IDs](#names-not-ids)).**
  - **Answers:** "what do we care about here, and in which order?"
  - **Why:** an option is not good or bad in itself, only against what is
    valued. With the order stated before any option is named, the choice
    follows from it, and a reader who orders the values differently sees
    which choice would change.
  - **Not:** priorities written after the decision, to fit it; a priority
    that no option, decision or risk cites.

### Options considered

The Options considered section lists the approaches that could address the Problem statement, at the architectural and strategic level.
Where the problem has parts that are decided apart, the options come in groups, one group per part, and the Decision names the option adopted in each group.
Each group has a `###` heading, `Group n: <part>`, so that a reader sees where one group ends and the next begins.
The options of a group are mutually exclusive.
Where they are not, that is most likely a question of scope.
It should be clear in which aspects they exclude one another.
For a question of scope, each option estimates the time and the number of changes needed to deliver each part or component.

Within a single option, the assessment is given together with the components and systems in its scope.

Each option shows its context and its strategy for the Problem statement.

The trade-offs are stated honestly against the priorities.
Each option stands under its name, `aopt_<area>_<slug>`, as a heading ([Names, not IDs](#names-not-ids)).
Where only one option was considered, its text says so and explains why, with the price that option carries.
Why: an option told fairly enough that someone who prefers it would recognise it lets a later reader, whose priorities have changed, reopen the choice without doing the work again.
It is bad practice to write an option set up to lose, or an alternative nobody weighed, written up to fill the list.
An option without a disadvantage is a bad sign as well.

Each option says what distinguishes it and the limits of its scope: which modules and systems it changes and which it leaves alone
([One problem, one record, one at a time](#one-problem-one-record-one-at-a-time)).
It does not go into detail on what exactly is changed or implemented; it sketches the general direction and highlights what sets it apart from the other options.

### Decision

- **The Decision section holds the decision, in a few bold sentences, and
  the reasons for it.**
  - **Answers:** "what was decided, and why this?"
  - **Why:** this is what other documents cite and what a reader years
    later looks for.
  - **Not:** the mechanism, which belongs in What changes.
- **The decision is in sentences that can be quoted alone. It names the
  option adopted in each group and states the limits of its scope as
  finalized: what it changes and what it leaves alone.**
  - **Why:** a sentence cited in another document is read without the text
    around it; which option is adopted is said here and not in Options
    considered; the limits of the scope are known once the options are
    weighed
    ([One problem, one record, one at a time](#one-problem-one-record-one-at-a-time)),
    so they are finalized here.
- **The rationale names each priority, the price the record accepts, and
  what stays without a guard. For a choice with contenders, one sentence
  then tells a reader with another order of priorities which option they
  would pick.**
  - **Why:** a reason that names its priority can be checked against the
    options. A price the rationale states shows that the author accepted
    it and did not overlook it.
  - **Not:** a rationale of benefits only.
- **Where question decisions shape the delivery, a paragraph names them
  with their question numbers and links them in Tactical decisions.**
  - **Why:** a reader of this section alone would otherwise miss decisions
    that shape the delivery.

### Tactical concerns

The Tactical concerns section holds what the author, often an agent, cannot settle from the code and the evidence,
and what a human has to explain or decide.

Its subsection `Open questions` holds the open questions and the ambiguities still to be addressed.
Its subsection `Tactical decisions` holds the questions with their answers.
It may hold questions of every kind: about what the system does, about the record itself, such as its number or its scope, or about how the work is delivered.

It gives agents and humans one place to record their questions about the record,
so that the questions do not overlap or get scattered around the code base, and the decisions on each problem are easy to find and track.
This is expected to help agents avoid asking a question twice, and to understand the record better.
A question that is trivial, and follows clearly from the Options considered and the Problem statement, does not go into Tactical concerns, unless the user adds it.
Agents may write the answers to questions when the user asks them to.

An open question holds what is asked, why it is still open and, where there are some, the choices it is between, and nothing of its answer.
Once answered, it moves to the `Tactical decisions` subsection with its answer, the choices the answer was made between and who decided it.

Whoever answers the questions must see clearly which of them are undecided and need attention.
Whoever reviews the record and the internal logic of its decisions has to see what was asked, and what was decided.

The `Tactical decisions` subsection holds the questions and their answers, with their numbers kept.

Each answered question gets a heading that starts with its number, followed by a name to refer to it by, starting with `td`, in the same format as `impl` or `bug`.

There is one `####` subsection for each question, with the choices it was made between where there were some, who decided it, and a link to the section that argues it.
Its fields are those of the [Skeleton](#skeleton): Question, Choices where there were some, Decision, Original decision where the decision came through an agent, Decided by, and References.
It answers what was decided along the way, by whom, where it was discussed, and which code blocks or other assets relate to it.
The subsection keeps who decided what, so that a decision is neither taken for a fact nor reopened by accident.
It indexes the decisions and does not restate their arguments.

### What changes

- **The What changes section describes the work: the commits in order,
  grouped in stages, and each implementation item under its name.**
  - **Answers:** "what exactly is done, and in which order?"
  - **Why:** a decision governs only through the work, so the work is
    written precisely enough that someone who took no part in the
    discussion can do it from here, and a reviewer can tell when an item
    is done.
  - **Not:** the argument for the decision told again.
- **A commit that has to come before the first stage stands under a
  heading of its own, before the stages, with the reason it comes first.**
  - **Why:** an order of commits whose reason is not given gets changed.
- **Each implementation item is a named heading with what changes, why,
  how, and what must hold once it is done, the changes in the imperative
  mood ([How the text is organised](#how-the-text-is-organised)). The unit
  tests that show an item works are the implementing agent's, not the
  record's ([Testing](#testing)).**
  - **Why:** an item without what must hold cannot be checked.
- **The mechanism lives here and nowhere else, except the code of a
  critical algorithm, which is written out in the Appendix under Code
  segments and linked from its item.**
  - **Why:** each fact has one place
    ([How the text is organised](#how-the-text-is-organised)), and code is
    looked up rather than read, so its place is the
    [Appendix](#appendix).
  - **Not:** code written out where its shape is enough.

### Consequences

- **The Consequences section says what becomes true once the record is
  applied, positive and negative.**
  - **Answers:** "what is true once this is applied, and how sure are we?"
  - **Why:** a decision is accepted for what follows from it, so that is
    said in one place and not left to be worked out from the items. The
    section comes after What changes because it refers to the stages and
    items there.
  - **Not:** advantages only; a failure that may happen, which is a risk.
- **The section ends with the confidence in what follows from the work and
  the condition that should trigger a re-evaluation.**
  - **Why:** the confidence and the condition for re-evaluation tell a
    later reader when the record stops being a safe guide.

### Risks

- **The Risks section says what can go wrong, for whom, and what stops it:
  backward compatibility first, preserved and not preserved; then the
  numbered risks.**
  - **Answers:** "what can go wrong, and what do I lose on upgrade?"
  - **Not:** a risk left out or softened so that the record looks safe.
- **Each risk has the concrete failure, as something that would be seen,
  and its guard, or the plain statement that it has none.**
  - **Why:** a failure described concretely can be tested and watched for;
    a risk that the record says has no guard is a price it accepts
    knowingly.
  - **Not:** "may cause problems".

### Affected systems and files

- **The Affected systems and files section shows the reach of the work: a
  table by system first, then a table of the files, one row each with the
  stage that changes it.**
  - **Answers:** "what does this touch?"
  - **Why:** a reviewer sees the reach at a glance; whoever keeps another
    system, the lab, the documentation or another repository, learns that
    it concerns them.
- **The table by system ends with a row for what is not affected.**
  - **Why:** that row ends a search before it starts.

### Testing

```yaml
- section: |
    The Testing section lists the corner cases that have to be tested, as
    numbered steps from the cheapest to the live one, and at the end what
    the tests cannot reach.
  answers: |
    "which corner cases have to be tested, and what negative scenarios may follow from them?"
  desc: |
    what is delivered unchecked is part of the decision, and a reader has
    to be able to see it.

- name: rule_adr_testing_corner_cases_not_tests
  rule: |
    The Testing section describes the corner cases that have to be
    tested, such as the conditions the implementation must meet that only
    the evidence or the lab know. It is not a description of the tests
    themselves but the foundation for developing them later.
  desc: |
    a record is written before the code, so this section is where the
    implementation meets what the designer could not see from the design.
  example: |
    a reply shape, a tool that refuses an image, a log that leaks secrets
    at Debug.

- name: rule_adr_testing_unit_tests_not_listed
  rule: |
    Unit tests are not listed: the agent implementing an item writes them
    as part of the item, and the item says only what must hold once it is
    done.
  desc: |
    the record does not have the full, exact picture of what will be
    implemented and how, so it cannot guide how unit tests are written;
    the agent implementing the item has that picture.
  example: |
    "a reply over the limit fails with an error naming the limit".
  wrong: |
    a count of unit tests, a fake server described, a list of unit-test
    cases.

- name: rule_adr_testing_step_names_case_condition_and_source
  rule: |
    Each step names one corner case, what has to hold there, and what it
    comes from: a finding, gap, rule, risk, question or implementation
    item. It says where only when the case can be seen in one place alone. An agent other than the author
    has to be able to build a test from it.
  desc: |
    a step is what a test is built from later. Who runs the test, what
    has to be in place first and its commands are known when the test is
    written, not when the record is, so they belong to the test.
  parts: |
    - the corner case: the edge or the condition, with a link to the
      finding, gap, rule, risk, question or implementation item it comes
      from;
    - what has to hold there, as something someone can observe: a status, a
      reply, a log line, what is left on the appliance; and what counts as
      a result when the case cannot be brought about, so that an unknown
      outcome becomes a result instead of being passed over;
    - where, only when the case can be seen in one place alone, such as the
      lab appliance.
  example: |
    "**A reply larger than `maxreplysize`**
    (`impl_plugin_rest_reply_size_limit`). The call fails with an error
    that names the limit, and no more of the reply is read."
  wrong: |
    "**Reply size test** (the lab machine, run by the user). Build the
    plugin, set `maxreplysize: 1000`, run `dev_cycle.py all` and look for
    the error in `plugin.log`": who runs it, the setting and the commands
    belong to the test written from the step.

- name: rule_adr_testing_step_detail_follows_the_case
  rule: How much a step spells out follows the nature of the case.
  desc: |
    the parts above are what a reader needs, in as many words as the case
    takes, not a form to fill in.
  example: |
    a simple case takes one sentence: a volume deleted twice, whose second
    delete is handled as "already gone" and not as an error. A scenario
    needs its sequence, its timing and what to watch: an appliance shut
    off by force while create and delete requests are in flight, how the
    cluster behaves under that load, and what each request is answered
    while the pool moves to the other node.

- name: rule_adr_testing_step_order_and_what_tests_cannot_reach
  rule: |
    The steps go from the cheapest to the live one, and the section ends
    with what the tests cannot reach.
  desc: a reader knows which findings have no cover in this delivery.

- name: rule_adr_testing_step_states_implementation_detail_it_depends_on
  rule: |
    A step that depends on an implementation detail says so, and that
    detail is written into the item that produces it.
  desc: |
    otherwise the implementer may remove, without knowing it, what the
    test built from the step reads.
  example: |
    a log line keeping its query string, an error text staying
    searchable.

- name: rule_adr_testing_results_kept_out_of_record
  rule: |
    Results go to the testing repository with the rest of the lab's data,
    not into the record.
  desc: |
    the record says what must hold; the lab's data changes with every run
    and carries lab details.
```

### Related documents

- **The Related documents section says what stands next to the record:
  what it depends on, replaces or prepares, and what it leaves to a later
  record. The designs, records, issues and repositories the record touches
  are listed one line each, with the link.**
  - **Answers:** "what else do I have to read, and where is what this
    leaves out?"
  - **Why:** a record draws a border around one problem. Here a reader
    looking for something beyond the border is sent on.
  - **Not:** "Relationship to other designs", the name of the section in
    the records written before 2026-12-21, which keep it until they are
    revised.
- **Its subsection Imported names lists the names that the record uses from
  other records. The names stand below the number and the title of the
  record that defines them, each a link to its heading there. A record that
  uses no such name says so in one sentence.**
  - **Answers:** "which names here belong to another record, and where are
    they described?"
  - **Why:** a record holds its own names under its own headings. What it
    takes from others stands in one place, and a check finds each imported
    name in its record, without a registry
    ([Names, not IDs](#names-not-ids)).
  - **Not:** a name of the record itself; a description of the name, which
    stays in its record.
- **Each thing deliberately left to a later record has a Future work
  subsection, with what is already known about it.**
  - **Why:** what was learned on the way but belongs to the next record is
    kept.
  - **Not:** the design of the future work.
- **A fault left to a later record is described once, as a known issue out
  of scope in the Appendix. Its Future work subsection links it and says what
  the next record needs.**
  - **Why:** each fact has one place
    ([How the text is organised](#how-the-text-is-organised)).

### Advice

- **The Advice section lists the findings, reviews, tracker entries and
  user decisions that went into the record and its decisions, each with
  its date.**
  - **Answers:** "what was this formed from, and when?"
  - **Why:** the body carries no history, so the history is here: a later
    reader can tell what was known when the decision was taken and what
    came after.

### Appendix

- **The Appendix holds what is looked up rather than read, and each thing in
  it is described there once; the rest of the record refers to it by name or
  by link.**
  - **Why:** a reader follows the argument without the catalogues in the
    way, and one who doubts a claim finds its entry in one known place.
  - **Not:** a finding described in Context and again in the Appendix; an
    argument for the decision that exists only in the Appendix.
- **Its parts come in alphabetical order of their headings, and a part the
  record does not need is left out.**
  - **Why:** a reader finds a part by its name, without knowing an order,
    and the order is the same in every record.
  - **Example:** `Bugs` comes first, `Crashes` comes after `Compliance
    matrix`, and `Known issues out of scope` comes after `ID sources`. A
    reference repository takes its place by its name.

  | Part | Holds | Form |
  |---|---|---|
  | Bugs | the findings of kind `bug` | one `bug_` heading per finding, its aspects under `#####` headings, after an opening sentence or two |
  | Code segments | the implementation of the important parts of the code, such as a critical algorithm; for a REST client, the paging: how the pages are loaded and how several pages are merged | one `diff_` heading per segment, named after the option or the implementation item it shows ([`diff_`](#diff_)). Under it, a line that links back to that option or item and says what the segment does, then one fenced code block |
  | Compliance matrix | where the code stands on each rule | a numbered table with one row per checked unit, such as a call, and a second with one row per rule |
  | Crashes | the findings of kind `crash` | as Bugs, with `crash_` headings |
  | Data loss | the findings of kind `dataloss` | as Bugs, with `dataloss_` headings |
  | Dead code | where the record has the part: the code it considers dead, each item with the explanation of why, what becomes of it, and its code | a bullet list by kind (files, functions, types, fields, keys); each item with its place, why it is dead, what becomes of it, and its code under it: as it is, for an item that stays, or as the diff that removes it, for an item that goes |
  | Evidence | the sources the facts come from, how they were checked, and what the check cannot show | a numbered table, one row per source: Source, What it is, Use; then one sentence on which source wins when two disagree |
  | Evidence gaps | what no source shows | one `gap_` heading per gap with a field table; then what the attempts to close them covered, and how the rest would be closed |
  | ID sources | where the names and every foreign numbering in the record come from | a numbered table: Names and IDs, Meaning, Source |
  | Known issues out of scope | what the record found and decided not to address | one `kisoofs_` heading per issue, its aspects under `#####` headings, after an opening sentence or two |
  | Measurements | the counts and sizes the record quotes | numbered tables, each under a bold line saying what was measured and on which commit |
  | Reference repositories | a repository the record measures against: what it holds, and the rules for using it | prose and numbered tables; only where the record depends on one |
  | Security findings | the findings of kind `security` | as Bugs, with `security_` headings |
  | Terms | the jargon | a numbered table: Term, Meaning |
  | What "compliant" means | the rules the code is checked against | one `rule_` heading per rule with a field table |

- **Where a record has a Dead code part, it holds the code the record
  considers dead, each item with the explanation of why.** The part says how
  it was checked that nothing reaches the code, and that the check shows
  only today's use. Each item then says what becomes of it: the work uses
  it, a later record may need it, or it is removed.
  - **Why:** "dead" is a claim. A reader has to see what shows that nothing
    reaches the code, and that it says nothing about later use.
  - **Not:** an item listed as dead without the check behind it; code the
    CLI or a test still calls; a promise to remove code that no decision
    takes.
- **Each item of a Dead code part shows its code right under it, from the
  commit named in Metadata.** An item that stays shows its code as it is. An
  item to remove shows the diff that removes it and nothing else, with the
  imports only it uses. Each diff applies alone and with the others in any
  order, so its context is kept short enough not to reach into another
  item's lines. Code longer than about forty lines is abridged to its
  signature and the lines that matter, with a comment that names the lines
  left out.
  - **Why:** a reader judges "dead" from the code itself, not from its name,
    and a diff per item lets the record keep or drop one item without the
    others.
  - **Example:** a constant to remove, under its bullet:

    ```diff
    --- a/pkg/driver/lunid.go
    +++ b/pkg/driver/lunid.go
    @@ -31,4 +31,2 @@
     
    -const MaxVolumeNameLength int = 248
    -
     const allowedSymbolsPattern = `^[-\w]+$`
    ```
  - **Not:** one diff for every item, which cannot be taken in part; a diff
    whose context reaches into another item's lines, so that the two apply
    in one order only; a list of names without their code.
- **A part of findings or of known issues opens with one or two sentences:
  what its entries have in common, and anything that holds for all of
  them.**
  - **Why:** what is true of the whole group is said once, not in every
    entry.
  - **Example:** "Error replies the code does not recognise. Each becomes an
    unknown error today."
  - **Not:** a statement in the opening that some entry contradicts.
- **A finding and a known issue out of scope are described in subsections:
  one `#####` heading per aspect, the aspects in the order below.**
  - **Why:** a reader who has seen one entry knows where to look in the
    next, and a subsection holds what a table cell cannot: a list, a code
    excerpt, a diagram.
  - **Parts:**

  | Entry | Aspects, in order |
  |---|---|
  | finding (`bug`, `crash`, `dataloss`, `security`) | **Where**: the file, line and function, or the call; a list when there are several. **What happens**: the fault, in the present tense. **Effect**: what a user or a caller sees, where that is not plain from the fault. **Evidence**: a recording, a live run, a code reading, another document's finding. **Found by**: see below. **Assigned to**: see below. **Supersedes**, only where the entry replaces a name: the old name in code font, with the date and why the understanding changed |
  | known issue out of scope (`kisoofs`) | **Where**, **What happens**, **Effect**, **Evidence** and **Found by**: as for a finding. **Why out of scope**: the reason, with a link to the decision, question or option that leaves it. **Left to**: the Future work subsection, record, design, issue file or tracker entry that takes it, or "nobody" with the reason. **Supersedes**: as for a finding |

  - **Example:** a part may name the fault's parts in its own words, as
    `######` headings under What happens, the same in every entry of that
    part: "Struct says" and "Appliance sends" for a type mismatch,
    "Recorded reply" and "Plugin expects" for an unrecognised error,
    "Crash" and "Trigger" for a crash.
  - **Not:** an aspect left empty; an aspect present in some entries of a
    part and absent in others without a reason; a `#####` heading that is
    not an aspect; a link to an aspect heading.
- **A fault that runs through several functions, processes or hosts is
  drawn under What happens: a call graph or a sequence diagram in
  Mermaid.**
  - **Why:** a path through five functions or two hosts reads at a glance
    in a drawing, and only slowly in sentences.
  - **Example:** a `flowchart` from the command through the driver to the
    REST call, with the error's way back to `main`; a `sequenceDiagram` of
    the request loop, the hook and the appliance, round by round; the
    `######` headings "A rejected login" and "A share read" for a fault
    with two causes.
  - **Not:** a diagram that says what the text does not; a diagram without
    a sentence before it that says what it shows; line numbers in a
    diagram, which the links under Where carry.
- **Every finding and known issue has a Found by aspect: who found the
  fault first, when, how, and the document that records it. An AI model is
  named with its name and its model ID.**
  - **Why:** a reader traces the finding to where it was first seen and to
    who saw it, and can ask them or repeat their method.
  - **Example:** "The full code review of v1.0.0, dated 2026-07-28, found
    it as D1. The review does not name who ran it, or which model.";
    "Claude Opus 5.5 (`claude-opus-5-5`), as a subagent checking ADR 0011
    against the code, on 2026-12-17."
  - **Not:** "AI" or "Claude" without the model; the author of the entry
    in place of the one who found the fault; a guess where the source names
    no one.
- **A gap and a rule have a field table: two columns without a header, the
  field in the first and its value in the second, the fields in the order
  below.**
  - **Why:** a gap or a rule is a few short facts, and a table keeps them
    side by side.
  - **Parts:**

  | Entry | Fields, in order |
  |---|---|
  | gap | **Kind**: a request sent differently from the evidence, or a situation never recorded. **What differs** or **Situation**. **Why it matters** or the code that depends on it. **Result**: what the attempts to close it showed, and the finding it became, if any |
  | rule | **Requirement**: what must hold. **Checked against**: the source or the tool that shows it |

  - **Not:** a field left empty.
- **Every finding has an "Assigned to" aspect: the implementation item, stage
  or commit of the record that takes it, as a link; or, while a question of
  the record decides it, "not assigned" and that question. A finding that
  the record decides not to address becomes a known issue out of scope.**
  - **Why:** a reader who lands on a finding sees who has it without
    searching, and the implementation item names the finding in return, so
    the two link each other. The aspect says who has the finding, not that
    it is fixed: a Proposed record has fixed nothing, and the aspect stays
    true when the work is done.
  - **Example:** "`impl_plugin_rest_error_catalogue`, stage 3"; "the
    `per_page` commit before stage 1"; "not assigned: question 2 decides
    it".
  - **Not:** "Fixed by", which claims work that has not happened; a finding
    whose only pointer to its item is in the part's opening sentence.

## Skeleton

````markdown
# NNNN — <problem>

## Table of Contents
[Table_of_Contents](#table-of-contents)

- [List_of_Tables](#list-of-tables)
- [Metadata](#metadata)
- [Status](#status)
- [Problem_statement](#problem-statement)
- [Context](#context)
  - [<subject>](#<subject>)
  - [Key_observations](#key-observations)
- [Priorities](#priorities)
- [Options_considered](#options-considered)
  - [Group_1_<part>](#group-1-<part>)
  - [Group_2_<part>](#group-2-<part>)
- [Decision](#decision)
- [Tactical_concerns](#tactical-concerns)
  - [Open_questions](#open-questions)
  - [Tactical_decisions](#tactical-decisions)
- [What_changes](#what-changes)
  - [Before_stage_1_<slug>](#before-stage-1-<slug>)
  - [Stage_1_<slug>](#stage-1-<slug>)
- [Consequences](#consequences)
- [Risks](#risks)
- [Affected_systems_and_files](#affected-systems-and-files)
- [Testing](#testing)
- [Related_documents](#related-documents)
  - [Imported_names](#imported-names)
  - [Future_work_<slug>](#future-work-<slug>)
- [Advice](#advice)
- [Appendix](#appendix)
  - [Bugs](#bugs)
  - [Code_segments](#code-segments)
  - [Compliance_matrix](#compliance-matrix)
  - [Crashes](#crashes)
  - [Data_loss](#data-loss)
  - [Dead_code](#dead-code)
  - [Evidence](#evidence)
  - [Evidence_gaps](#evidence-gaps)
  - [ID_sources](#id-sources)
  - [Known_issues_out_of_scope](#known-issues-out-of-scope)
  - [Measurements](#measurements)
  - [<repository>](#<repository>)
  - [Security_findings](#security-findings)
  - [Terms](#terms)
  - [What_compliant_means](#what-compliant-means)

## List of Tables
[List_of_Tables](#list-of-tables)

1. `tbl_<tag>` — **<Title>**

## Metadata
[Metadata](#metadata)

Date: YYYY-MM-DD (<decision>); written down YYYY-MM-DD
Driver: <name>
Approver: <name>
Code: commit `<hash>`, called "the current code". Line numbers refer to it.
Implementation: the [What changes](#what-changes) section, <how delivered>

## Status
[Status](#status)

Proposed

## Problem statement
[Problem_statement](#problem-statement)

<A few plain sentences that read as one piece: what is wrong or missing,
what has to change, what the desired operation or capability looks like.>

## Context
[Context](#context)

### <subject>
[<subject>](#<subject>)

**<the fact the decision rests on>.** <explanation> <table or links>

### Key observations
[Key_observations](#key-observations)

1. **<conclusion>.** <why it follows>

## Priorities
[Priorities](#priorities)

The project values that weigh on this document, in the order they weigh here:

1. **<value>.**

## Options considered
[Options_considered](#options-considered)

<the parts of the Problem statement decided here, one group each; what was
decided as questions instead>

### Group 1: <part>
[Group_1_<part>](#group-1-<part>)

<the part that this group decides; a problem of one part has no group
headings, and its options stand here>

#### aopt_<area>_<slug>

**<Title>.** <what distinguishes it, in a few sentences; how far it
reaches: what it changes and what it leaves alone; a link to its diff, where
it has one>

Advantages: ... (priorities n, m)
Disadvantages: ... (priority k)

#### aopt_<area>_<slug>

**<Title>.** <what distinguishes it, in a few sentences; how far it
reaches: what it changes and what it leaves alone; a link to its diff, where
it has one>

Advantages: ... (priority k)
Disadvantages: ... (priorities n, m)

### Group 2: <part>
[Group_2_<part>](#group-2-<part>)

<the part that this group decides; for a group where only one option was
considered, its one option:>

#### aopt_<area>_<slug>

**<Title>.** Only one option was considered. <why; the price it carries;
how far it reaches>

## Decision
[Decision](#decision)

**<the decision that has been taken, in a few sentences: the option
adopted, [aopt_<area>_<slug>](#aopt_<area>_<slug>), and the limits of its
scope>.**

Rationale: ... (priority 1) ... (priority 2). A reader who puts <other
priority> first would choose [aopt_<area>_<slug>](#aopt_<area>_<slug>).

<where question decisions shape the delivery: the paragraph naming them, with
their question numbers and links to them in Tactical decisions>

## Tactical concerns
[Tactical_concerns](#tactical-concerns)

### Open questions
[Open_questions](#open-questions)

<The questions that are not clear to the agent and need an explicit
explanation from a human. Once a question has a clear answer, or a human has
decided it, the question moves with its answer to `Tactical decisions`.>

- **1. <the question, in one plain sentence>?** <for a question about the
  system: what happens today, and what is expected>

  The question is open for <n> reasons:
  - <a reason, opening with its claim>

  The choices:
  - <a verb and what is done>: <what it costs>;
  - <a verb and what is done>: <what it costs>.

### Tactical decisions
[Tactical_decisions](#tactical-decisions)

#### 1 `td_<area>_<slug>`

**Question**
<the text of the question>

**Choices**
<the choices the decision was made between, where there were some>

**Decision**
<the text of the decision>

**Original decision**
<where the decision came through an agent, the user's own words>

**Decided by**
<who made the decision>

**References**
<where it is argued and discussed; the code blocks or other assets it
relates to>

## What changes
[What_changes](#what-changes)

### Before stage 1: <slug>
[Before_stage_1_<slug>](#before-stage-1-<slug>)

<only for a commit that has to come before the stages: what it changes and
why it comes first>

### Stage 1: <slug>
[Stage_1_<slug>](#stage-1-<slug>)

#### impl_<area>_<slug>

**<Title>.** <the change, in the imperative mood; why; how; what must hold
once it is done; a link to its diff, where it has one>

##### Supersedes

<only where the item takes the place of a finding: the old name in code font;
when and why the understanding changed>

## Consequences
[Consequences](#consequences)

- ...

Confidence: ...
Re-evaluate when ...

## Risks
[Risks](#risks)

**Backward compatibility, preserved.** ...
**Backward compatibility, not preserved.** ...

1. **<risk>.** <failure>. Guard: ...

## Affected systems and files
[Affected_systems_and_files](#affected-systems-and-files)

**Table n — <Title>** · `tbl_<tag>`

| System | Effect of this document | Where |
|---|---|---|
| Not affected | ... | |

**Table n — <Title>** · `tbl_<tag>`

| File | Change | Stage |
|---|---|---|

## Testing
[Testing](#testing)

1. **<corner case>** ([<finding, gap, rule, risk, question or item>](#<anchor>)). <What has
   to hold there, as something observed, and what counts as a result when
   the case cannot be brought about; where, only when the case can be seen
   in one place alone. One sentence for a simple case, the sequence and the
   timing for a scenario.>

## Related documents
[Related_documents](#related-documents)

- ...

### Imported names
[Imported_names](#imported-names)

- ADR <NNNN>, [<title>](<NNNN>-<slug>.md):
  - [<kind>_<area>_<slug>](<NNNN>-<slug>.md#<kind>_<area>_<slug>)

<or: "This document uses no name of another record.">

### Future work: <slug>
[Future_work_<slug>](#future-work-<slug>)

## Advice
[Advice](#advice)

- <source> (YYYY-MM-DD): ...

## Appendix
[Appendix](#appendix)

<the parts in alphabetical order of their headings, each only where the
record needs it; a reference repository goes where its own heading falls>

### Bugs
[Bugs](#bugs)

<what the bugs have in common>

#### bug_<area>_<slug>

##### Where

<file:line, function or call; a list when there are several>

##### What happens

<the fault, in the present tense; a call graph or a sequence diagram where it
runs through several functions or hosts; `######` headings where it has
several paths>

##### Effect

...

##### Evidence

...

##### Found by

<a person, a review, a record, or a model by name and model ID; the date, the
method and the document that records it>

##### Assigned to

<impl item, stage or commit; "not assigned: question n decides it">

##### Supersedes

<only where the entry replaces a name: the old name in code font; when and
why the understanding changed>

### Code segments
[Code_segments](#code-segments)

#### diff_<area>_<slug>

Diff of [aopt_<area>_<slug>](#aopt_<area>_<slug>) or of
[impl_<area>_<slug>](#impl_<area>_<slug>). <what it does, in a sentence or
two; on what code it applies>

```<language>
<the code of the critical algorithm>
```

### Compliance matrix
[Compliance_matrix](#compliance-matrix)

### Crashes
[Crashes](#crashes)

<as Bugs, with `crash_` headings>

### Data loss
[Data_loss](#data-loss)

<as Bugs, with `dataloss_` headings>

### Dead code
[Dead_code](#dead-code)

<only where the record has dead code: how it was checked that nothing
reaches it, and what becomes of each item: used by the work, needed by a
later record, or removed>

**Functions**

- <name> (`file:line`): <why it is dead>; <what becomes of it>

  ```go
  <its code, for an item that stays>
  ```

- <name> (`file:line`): <why it is dead>; removed (<the question or item that
  decides it>)

  ```diff
  <the diff that removes it and nothing else>
  ```

**Files**, **Types**, **Fields** and **Keys**: the same.

### Evidence
[Evidence](#evidence)

<in a record whose findings carry an Evidence aspect, this heading is not the
first with its text: its anchor is `#evidence-<n>`, where n is the number of
Evidence aspects above it, and the Table of Contents and the line above link
that anchor>

### Evidence gaps
[Evidence_gaps](#evidence-gaps)

#### gap_<area>_<slug>

| | |
|---|---|
| Kind | <a request sent differently, or a situation never recorded> |
| Situation | ... |
| Why it matters | ... |
| Result | ... |

### ID sources
[ID_sources](#id-sources)

### Known issues out of scope
[Known_issues_out_of_scope](#known-issues-out-of-scope)

<what the issues have in common>

#### kisoofs_<area>_<slug>

##### Where

<file:line, function or call>

##### What happens

...

##### Effect

...

##### Evidence

...

##### Found by

<as for a finding; it stays when a finding becomes a known issue>

##### Why out of scope

<the reason; the decision, question or option that leaves it>

##### Left to

<a Future work subsection, record, design, issue file or tracker entry;
"nobody: <reason>">

##### Supersedes

<as for a finding>

### Measurements
[Measurements](#measurements)

### <reference repository>
[<repository>](#<repository>)

<only where the document measures against a repository: what it holds and
the rules for using it>

### Security findings
[Security_findings](#security-findings)

<as Bugs, with `security_` headings>

### Terms
[Terms](#terms)

### What "compliant" means
[What_compliant_means](#what-compliant-means)

#### rule_<area>_<slug>

| | |
|---|---|
| Requirement | ... |
| Checked against | ... |
````
