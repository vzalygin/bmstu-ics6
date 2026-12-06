implement main
    open core

class facts - knowledge
    symptom : (integer Id, string Text).
    conclusion : (integer Id, string Text).

class facts
    answer : (integer Id, integer Value).

class predicates
    load : () determ.
    ask : (integer Id).
    readAnswer : () -> integer.
    has : (integer Id) determ.
    showResults : ().

clauses
    run() :-
        if load() then
            stdio::write("Введите 1, если признак есть, или 0, если его нет.\n\n"),
            ask(1),
            showResults()
        end if,
        stdio::write("\nНажмите Enter для завершения."),
        _ = stdio::readLine().

    load() :-
        ExeName = exe_api::getModuleNameByAddress(exe_api::hInstanceExe),
        FileName = string::concat(fileName::getPath(ExeName), "dbfile.txt"),
        try
            file::consult(FileName, knowledge)
        catch _Error do
            stdio::write("Не удалось загрузить базу: ", FileName, "\n"),
            fail
        end try.

    ask(Id) :-
        symptom(Id, Text),
        !,
        stdio::write("F", Id, ". ", Text, " [1/0]: "),
        Value = readAnswer(),
        assert(answer(Id, Value)),
        ask(Id + 1).
    ask(_).

    readAnswer() = Value :-
        Line = string::trim(stdio::readLine()),
        if Line = "1" then
            Value = 1
        elseif Line = "0" then
            Value = 0
        else
            stdio::write("Введите 1 или 0: "),
            Value = readAnswer()
        end if.

    % R6: F19 <- F18
    has(19) :- !, (answer(19, 1); has(18)), !.
    % R1: F20 <- F4 or F5 or F6.
    has(20) :- !, (has(4); has(5); has(6)), !.
    % R2: F21 <- F7 or F8.
    has(21) :- !, (has(7); has(8)), !.
    % R3: F22 <- F9 or F10 or F11.
    has(22) :- !, (has(9); has(10); has(11)), !.
    % R4: F23 <- F12 or F13 or F14 or F15.
    has(23) :- !, (has(12); has(13); has(14); has(15)), !.
    % R5: F24 <- F16 or F17.
    has(24) :- !, (has(16); has(17)), !.
    % R7: F25 <- F18 or F19.
    has(25) :- !, (has(18); has(19)), !.
    % R8: F26 <- F1 or F2 or F3 or F20 or ... or F25.
    has(26) :- !,
        (has(1); has(2); has(3); has(20); has(21); has(22);
         has(23); has(24); has(25)), !.
    has(Id) :- answer(Id, 1), !.

    showResults() :-
        stdio::write("\nЗаключения:\n"),
        foreach conclusion(Id, Text) do
            if has(Id) then
                stdio::write("F", Id, ": ", Text, "\n")
            end if
        end foreach,
        if not(has(26)) then
            stdio::write("Описанные симптомы не выявлены по введённым ответам.\n")
        end if.

end implement main

goal
    console::runUtf8(main::run).
