Database
    question(integer, string, string)
    user_answer(integer, string)

Predicates
    start
    ask(integer)
    check
    show_result(integer, string, string)

Goal start.

Clauses

start:-
    makewindow(1, 112, 94, "Var 11", 0, 0, 25, 80),
    dir("C:\\", "*.BD", FileName), !, consult(FileName),
    retractall(user_answer(_,_)),
    write("Answer the questions."), nl, nl,
    ask(1), nl,
    write("Results:"), nl,
    check, nl,
    readchar(_).

start:-
    write("File QUESTIONS.BD not found."), readchar(_).

ask(N):-
    question(N, Question, _),
    write(N, ". ", Question), nl,
    write("Your answer: "), readln(Answer),
    assert(user_answer(N, Answer)), nl,
    N1=N+1, !, ask(N1).
ask(_).

check:-
    user_answer(N, Answer),
    question(N, _, CorrectAnswer),
    show_result(N, Answer, CorrectAnswer),
    fail.
check.

show_result(N, Answer, Answer):-
    write(N, ". Correct"), nl, !.
show_result(N, Answer, CorrectAnswer):-
    write(N, ". Incorrect"), nl,
    write("   Your answer: ", Answer), nl,
    write("   Correct answer: ", CorrectAnswer), nl.
