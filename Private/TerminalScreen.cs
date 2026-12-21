using System;
using System.Collections.Generic;
using System.Text;

namespace CliScrollMenu
{
    // The screen of a terminal, kept in memory. A program that runs on a pseudo console sends
    // text and escape codes. Feed takes those and this class keeps track of what the screen
    // looks like because of them: the characters, the cursor, and the rows that scrolled off
    // the top (the history). Nothing in here touches the real console.
    //
    // It knows the escape codes that console programs and the common terminal programs use.
    // One it does not know is read to its end and then dropped, so it never ends up on
    // screen as text.
    //
    // Lines are counted from the oldest row of the history, so the first row of the screen
    // itself is line number HistoryCount.
    public sealed class TerminalScreen
    {
        // How a cell is drawn, apart from its text
        private struct Look
        {
            public int Fore;
            public int Back;
        }

        private sealed class Row
        {
            // null is a cell nothing was written in
            public string[] Text;
            public Look[] Looks;
            // the text ran on into the next row because this one was full
            public bool Wrapped;

            public Row(int columns, Look look)
            {
                Text = new string[columns];
                Looks = new Look[columns];
                for (int c = 0; c < columns; c++)
                {
                    Looks[c] = look;
                }
            }
        }

        // Where Feed is in what the program sends
        private enum State
        {
            Text,
            // an escape character came, the next one says what kind of code it is
            Escape,
            // a code of 2 characters that is not used, the second one still has to come
            SkipOne,
            // ESC [ came, numbers follow and then a letter that says what to do
            Csi,
            // inside a window title or another string that is not shown
            Hidden,
            // an escape character inside such a string, most likely the start of its end
            HiddenEscape
        }

        private const int DefaultColor = -1;
        private const char Esc = (char)27;

        private int columns;
        private int rows;
        private readonly int maxHistory;

        private Row[] screen;
        // the history is a ring, so dropping the oldest row does not move all the others
        private Row[] history;
        private int historyStart;
        private int historyCount;

        private int cursorRow;
        private int cursorColumn;
        // The cursor is on the last column and the row is full. The next character goes on the
        // next row, but not before it comes: a full row followed by a new line must not leave
        // an empty row behind
        private bool wrapPending;
        private Look look;
        // the rows that move when the screen scrolls
        private int scrollTop;
        private int scrollBottom;
        // first half of a character that takes 2 chars in a string
        private char highSurrogate;

        private State state;
        // the parts of the ESC [ code that is being read: the ? in front, the numbers, and if
        // there was anything between the numbers and the letter
        private char csiPrefix;
        private readonly StringBuilder csiNumbers = new StringBuilder();
        private bool csiIntermediate;

        private bool cursorVisible = true;
        private bool autoWrap = true;
        private int savedRow;
        private int savedColumn;
        private Look savedLook;
        // The screen a full screen program switches to. While it is in use the normal one
        // is kept here
        private bool alternate;
        private Row[] normalScreen;
        // what the program asked and has not been told yet
        private readonly StringBuilder replies = new StringBuilder();

        public TerminalScreen(int columns, int rows, int maxHistory)
        {
            this.columns = Math.Max(1, columns);
            this.rows = Math.Max(1, rows);
            this.maxHistory = Math.Max(0, maxHistory);

            look = PlainLook();
            savedLook = look;
            history = new Row[this.maxHistory];
            screen = NewScreen();
            scrollBottom = this.rows - 1;
        }

        public int Columns
        {
            get { return columns; }
        }

        public int Rows
        {
            get { return rows; }
        }

        // where the next character goes, counted from 0
        public int CursorRow
        {
            get { return cursorRow; }
        }

        public int CursorColumn
        {
            get { return cursorColumn; }
        }

        // false when the program has switched its cursor off
        public bool CursorVisible
        {
            get { return cursorVisible; }
        }

        // true while a full screen program has its own screen up
        public bool AlternateScreen
        {
            get { return alternate; }
        }

        // how many rows have scrolled off the top
        public int HistoryCount
        {
            get { return historyCount; }
        }

        // the history plus the rows of the screen up to the last one that has something on it
        public int LineCount
        {
            get
            {
                for (int r = rows - 1; r >= 0; r--)
                {
                    if (HasText(screen[r]))
                    {
                        return historyCount + r + 1;
                    }
                }
                return historyCount;
            }
        }

        // Takes what the program sent. It does not have to be whole lines
        public void Feed(string text)
        {
            if (text == null)
            {
                return;
            }
            for (int i = 0; i < text.Length; i++)
            {
                Take(text[i]);
            }
        }

        // What the program is waiting to hear, because it asked where the cursor is or what kind
        // of terminal this is. It has to be written to the program. Empty when it asked nothing
        public string TakeReplies()
        {
            string text = replies.ToString();
            replies.Length = 0;
            return text;
        }

        // The text of a line without the spaces at the end. Empty for a line that is not there
        public string GetLineText(int index)
        {
            Row row = RowAt(index);
            if (row == null)
            {
                return "";
            }

            StringBuilder text = new StringBuilder();
            for (int c = 0; c < row.Text.Length; c++)
            {
                if (row.Text[c] == null)
                {
                    text.Append(' ');
                }
                else
                {
                    text.Append(row.Text[c]);
                }
            }
            return text.ToString().TrimEnd();
        }

        private static Look PlainLook()
        {
            Look plain = new Look();
            plain.Fore = DefaultColor;
            plain.Back = DefaultColor;
            return plain;
        }

        private static bool HasText(Row row)
        {
            for (int c = 0; c < row.Text.Length; c++)
            {
                string cell = row.Text[c];
                if (cell != null && cell.Length > 0 && cell != " ")
                {
                    return true;
                }
                // a coloured bar is something to look at as well
                if (row.Looks[c].Back != DefaultColor)
                {
                    return true;
                }
            }
            return false;
        }

        private Row RowAt(int index)
        {
            if (index < 0)
            {
                return null;
            }
            if (index < historyCount)
            {
                return history[(historyStart + index) % maxHistory];
            }
            if (index - historyCount < rows)
            {
                return screen[index - historyCount];
            }
            return null;
        }

        private Row[] NewScreen()
        {
            Row[] made = new Row[rows];
            for (int r = 0; r < rows; r++)
            {
                made[r] = new Row(columns, PlainLook());
            }
            return made;
        }

        private void Take(char c)
        {
            switch (state)
            {
                case State.Escape:
                    TakeEscape(c);
                    break;
                case State.SkipOne:
                    state = State.Text;
                    break;
                case State.Csi:
                    TakeCsi(c);
                    break;
                case State.Hidden:
                    // a bell ends it, and so do the 2 control characters that cancel a code
                    if (c == (char)7 || c == (char)24 || c == (char)26)
                    {
                        state = State.Text;
                    }
                    else if (c == Esc)
                    {
                        state = State.HiddenEscape;
                    }
                    break;
                case State.HiddenEscape:
                    // ESC \ is the proper end. Anything else after the escape is a new code,
                    // and the string is over as well
                    state = State.Text;
                    if (c != '\\')
                    {
                        TakeEscape(c);
                    }
                    break;
                default:
                    TakeText(c);
                    break;
            }
        }

        private void TakeText(char c)
        {
            if (c < ' ' || c == (char)127)
            {
                Control(c);
                return;
            }

            if (char.IsHighSurrogate(c))
            {
                highSurrogate = c;
                return;
            }
            string text;
            if (char.IsLowSurrogate(c))
            {
                if (highSurrogate == (char)0)
                {
                    // half a character, there is nothing to show
                    return;
                }
                text = new string(new char[] { highSurrogate, c });
            }
            else
            {
                text = c.ToString();
            }
            highSurrogate = (char)0;
            Put(text);
        }

        // The character after an escape
        private void TakeEscape(char c)
        {
            state = State.Text;
            switch (c)
            {
                case '[':
                    state = State.Csi;
                    csiPrefix = (char)0;
                    csiNumbers.Length = 0;
                    csiIntermediate = false;
                    break;
                case ']':
                case 'P':
                case 'X':
                case '^':
                case '_':
                    // window title, device control and the like
                    state = State.Hidden;
                    break;
                case '(':
                case ')':
                case '*':
                case '+':
                case '#':
                case '%':
                case ' ':
                    // character sets and such, one more character belongs to it
                    state = State.SkipOne;
                    break;
                case '7':
                    SaveCursor();
                    break;
                case '8':
                    RestoreCursor();
                    break;
                case 'D':
                    LineFeed();
                    break;
                case 'E':
                    cursorColumn = 0;
                    LineFeed();
                    break;
                case 'M':
                    ReverseLineFeed();
                    break;
                case 'c':
                    Reset();
                    break;
                case Esc:
                    state = State.Escape;
                    break;
            }
        }

        // A character of an ESC [ code
        private void TakeCsi(char c)
        {
            if (c < ' ')
            {
                // a control character in the middle of a code is done straight away, the code
                // carries on after it. An escape starts a new one
                Control(c);
                return;
            }
            if ((c >= '0' && c <= '9') || c == ';' || c == ':')
            {
                // nothing a program sends is anywhere near this long
                if (csiNumbers.Length < 64)
                {
                    csiNumbers.Append(c);
                }
                return;
            }
            if (c >= '<' && c <= '?')
            {
                csiPrefix = c;
                return;
            }
            if (c >= ' ' && c <= '/')
            {
                csiIntermediate = true;
                return;
            }

            state = State.Text;
            if (c >= '@' && c <= '~')
            {
                DoCsi(c);
            }
        }

        // The numbers of the code that was read, 0 where one was left out
        private List<int> CsiNumbers()
        {
            List<int> numbers = new List<int>();
            int number = 0;
            for (int i = 0; i < csiNumbers.Length; i++)
            {
                char c = csiNumbers[i];
                if (c == ';' || c == ':')
                {
                    numbers.Add(number);
                    number = 0;
                }
                else if (number < 100000)
                {
                    number = number * 10 + (c - '0');
                }
            }
            numbers.Add(number);
            return numbers;
        }

        // A number of the code, or what it stands for when it was left out or is 0
        private static int Number(List<int> numbers, int index, int whenMissing)
        {
            if (index < numbers.Count && numbers[index] > 0)
            {
                return numbers[index];
            }
            return whenMissing;
        }

        private void DoCsi(char final)
        {
            List<int> numbers = CsiNumbers();

            if (csiIntermediate)
            {
                // cursor shapes, soft resets and others that change nothing that is kept here
                return;
            }
            if (csiPrefix == '?')
            {
                if (final == 'h' || final == 'l')
                {
                    for (int i = 0; i < numbers.Count; i++)
                    {
                        SetMode(numbers[i], final == 'h');
                    }
                }
                return;
            }
            if (csiPrefix != (char)0)
            {
                return;
            }

            int count = Number(numbers, 0, 1);
            switch (final)
            {
                case 'A':
                    MoveTo(cursorRow - count, cursorColumn);
                    break;
                case 'B':
                    MoveTo(cursorRow + count, cursorColumn);
                    break;
                case 'C':
                    MoveTo(cursorRow, cursorColumn + count);
                    break;
                case 'D':
                    MoveTo(cursorRow, cursorColumn - count);
                    break;
                case 'E':
                    MoveTo(cursorRow + count, 0);
                    break;
                case 'F':
                    MoveTo(cursorRow - count, 0);
                    break;
                case 'G':
                case '`':
                    MoveTo(cursorRow, count - 1);
                    break;
                case 'd':
                    MoveTo(count - 1, cursorColumn);
                    break;
                case 'H':
                case 'f':
                    MoveTo(count - 1, Number(numbers, 1, 1) - 1);
                    break;
                case 'J':
                    EraseDisplay(numbers[0]);
                    break;
                case 'K':
                    EraseLine(numbers[0]);
                    break;
                case 'X':
                    Erase(cursorRow, cursorColumn, cursorColumn + count - 1);
                    break;
                case '@':
                    InsertCells(count);
                    break;
                case 'P':
                    DeleteCells(count);
                    break;
                case 'L':
                    InsertRows(count);
                    break;
                case 'M':
                    DeleteRows(count);
                    break;
                case 'S':
                    ScrollUp(count);
                    break;
                case 'T':
                    ScrollDown(count);
                    break;
                case 'r':
                    SetScrollRegion(Number(numbers, 0, 1) - 1, Number(numbers, 1, rows) - 1);
                    break;
                case 's':
                    SaveCursor();
                    break;
                case 'u':
                    RestoreCursor();
                    break;
                case 'n':
                    if (numbers[0] == 6)
                    {
                        replies.Append(Esc).Append('[').Append(cursorRow + 1).Append(';').Append(cursorColumn + 1).Append('R');
                    }
                    else if (numbers[0] == 5)
                    {
                        replies.Append(Esc).Append("[0n");
                    }
                    break;
                case 'c':
                    if (numbers[0] == 0)
                    {
                        // a plain VT100 with nothing special on it
                        replies.Append(Esc).Append("[?1;0c");
                    }
                    break;
            }
        }

        private void SetMode(int mode, bool on)
        {
            switch (mode)
            {
                case 7:
                    autoWrap = on;
                    if (!on)
                    {
                        wrapPending = false;
                    }
                    break;
                case 25:
                    cursorVisible = on;
                    break;
                case 47:
                case 1047:
                    SwitchScreen(on);
                    break;
                case 1049:
                    // this one also remembers where the cursor was on the normal screen
                    if (on && !alternate)
                    {
                        SaveCursor();
                    }
                    SwitchScreen(on);
                    if (!on)
                    {
                        RestoreCursor();
                    }
                    break;
            }
        }

        private void SwitchScreen(bool toAlternate)
        {
            if (toAlternate == alternate)
            {
                return;
            }
            if (toAlternate)
            {
                normalScreen = screen;
                screen = NewScreen();
            }
            else
            {
                screen = normalScreen;
                normalScreen = null;
            }
            alternate = toAlternate;
            scrollTop = 0;
            scrollBottom = rows - 1;
            wrapPending = false;
        }

        private void SaveCursor()
        {
            savedRow = cursorRow;
            savedColumn = cursorColumn;
            savedLook = look;
        }

        private void RestoreCursor()
        {
            MoveTo(savedRow, savedColumn);
            look = savedLook;
        }

        // Puts the cursor on a cell. One outside the screen becomes the nearest one inside
        private void MoveTo(int row, int column)
        {
            cursorRow = Math.Max(0, Math.Min(rows - 1, row));
            cursorColumn = Math.Max(0, Math.Min(columns - 1, column));
            wrapPending = false;
        }

        // Empties the cells from first to last of a row
        private void Erase(int row, int first, int last)
        {
            Row target = screen[row];
            last = Math.Min(columns - 1, last);
            for (int c = Math.Max(0, first); c <= last; c++)
            {
                target.Text[c] = null;
                target.Looks[c] = PlainLook();
            }
            if (first <= 0 && last >= columns - 1)
            {
                target.Wrapped = false;
            }
        }

        // 0 is from the cursor to the end of the row, 1 from the start of the row up to the
        // cursor, 2 the whole row
        private void EraseLine(int what)
        {
            if (what == 0)
            {
                Erase(cursorRow, cursorColumn, columns - 1);
            }
            else if (what == 1)
            {
                Erase(cursorRow, 0, cursorColumn);
            }
            else if (what == 2)
            {
                Erase(cursorRow, 0, columns - 1);
            }
        }

        // The same for the whole screen. 3 is the history
        private void EraseDisplay(int what)
        {
            if (what == 0)
            {
                Erase(cursorRow, cursorColumn, columns - 1);
                for (int r = cursorRow + 1; r < rows; r++)
                {
                    Erase(r, 0, columns - 1);
                }
            }
            else if (what == 1)
            {
                for (int r = 0; r < cursorRow; r++)
                {
                    Erase(r, 0, columns - 1);
                }
                Erase(cursorRow, 0, cursorColumn);
            }
            else if (what == 2)
            {
                for (int r = 0; r < rows; r++)
                {
                    Erase(r, 0, columns - 1);
                }
            }
            else if (what == 3)
            {
                historyStart = 0;
                historyCount = 0;
            }
        }

        // Makes room at the cursor, what is right of it moves along and falls off the end
        private void InsertCells(int count)
        {
            Row row = screen[cursorRow];
            count = Math.Min(count, columns - cursorColumn);
            for (int c = columns - 1; c >= cursorColumn + count; c--)
            {
                row.Text[c] = row.Text[c - count];
                row.Looks[c] = row.Looks[c - count];
            }
            Erase(cursorRow, cursorColumn, cursorColumn + count - 1);
        }

        // Takes cells out at the cursor, what is right of them moves up
        private void DeleteCells(int count)
        {
            Row row = screen[cursorRow];
            count = Math.Min(count, columns - cursorColumn);
            for (int c = cursorColumn; c < columns - count; c++)
            {
                row.Text[c] = row.Text[c + count];
                row.Looks[c] = row.Looks[c + count];
            }
            Erase(cursorRow, columns - count, columns - 1);
        }

        // Empty rows at the cursor, the rows from there to the end of the scroll region move down
        private void InsertRows(int count)
        {
            if (cursorRow < scrollTop || cursorRow > scrollBottom)
            {
                return;
            }
            int top = scrollTop;
            scrollTop = cursorRow;
            ScrollDown(count);
            scrollTop = top;
            cursorColumn = 0;
            wrapPending = false;
        }

        private void DeleteRows(int count)
        {
            if (cursorRow < scrollTop || cursorRow > scrollBottom)
            {
                return;
            }
            // these rows are thrown away, they did not scroll off the top
            for (int n = 0; n < Math.Min(count, rows); n++)
            {
                for (int r = cursorRow; r < scrollBottom; r++)
                {
                    screen[r] = screen[r + 1];
                }
                screen[scrollBottom] = new Row(columns, PlainLook());
            }
            cursorColumn = 0;
            wrapPending = false;
        }

        private void SetScrollRegion(int top, int bottom)
        {
            if (top < 0 || bottom >= rows || top >= bottom)
            {
                top = 0;
                bottom = rows - 1;
            }
            scrollTop = top;
            scrollBottom = bottom;
            MoveTo(0, 0);
        }

        // Back to how a terminal starts out
        private void Reset()
        {
            SwitchScreen(false);
            screen = NewScreen();
            look = PlainLook();
            savedLook = look;
            savedRow = 0;
            savedColumn = 0;
            cursorVisible = true;
            autoWrap = true;
            scrollTop = 0;
            scrollBottom = rows - 1;
            MoveTo(0, 0);
        }

        private void Control(char c)
        {
            switch ((int)c)
            {
                case 27:
                    state = State.Escape;
                    break;
                case 8:
                    // backspace
                    if (cursorColumn > 0)
                    {
                        cursorColumn--;
                    }
                    wrapPending = false;
                    break;
                case 9:
                    // tab, there is a stop every 8 columns
                    cursorColumn = Math.Min(columns - 1, (cursorColumn / 8 + 1) * 8);
                    wrapPending = false;
                    break;
                case 10:
                case 11:
                case 12:
                    LineFeed();
                    break;
                case 13:
                    cursorColumn = 0;
                    wrapPending = false;
                    break;
            }
        }

        private void Put(string text)
        {
            if (wrapPending)
            {
                screen[cursorRow].Wrapped = true;
                cursorColumn = 0;
                LineFeed();
            }

            Row row = screen[cursorRow];
            row.Text[cursorColumn] = text;
            row.Looks[cursorColumn] = look;

            if (cursorColumn < columns - 1)
            {
                cursorColumn++;
            }
            else if (autoWrap)
            {
                wrapPending = true;
            }
        }

        private void LineFeed()
        {
            wrapPending = false;
            if (cursorRow == scrollBottom)
            {
                ScrollUp(1);
            }
            else if (cursorRow < rows - 1)
            {
                cursorRow++;
            }
        }

        // Up one row, and when that is the top of the scroll region the rows move down instead
        private void ReverseLineFeed()
        {
            wrapPending = false;
            if (cursorRow == scrollTop)
            {
                ScrollDown(1);
            }
            else if (cursorRow > 0)
            {
                cursorRow--;
            }
        }

        private void ScrollDown(int count)
        {
            for (int n = 0; n < Math.Min(count, rows); n++)
            {
                for (int r = scrollBottom; r > scrollTop; r--)
                {
                    screen[r] = screen[r - 1];
                }
                screen[scrollTop] = new Row(columns, PlainLook());
            }
        }

        private void ScrollUp(int count)
        {
            for (int n = 0; n < count; n++)
            {
                // only what goes off the top of the normal screen is worth keeping
                if (scrollTop == 0 && !alternate)
                {
                    AddToHistory(screen[0]);
                }
                for (int r = scrollTop; r < scrollBottom; r++)
                {
                    screen[r] = screen[r + 1];
                }
                screen[scrollBottom] = new Row(columns, PlainLook());
            }
        }

        private void AddToHistory(Row row)
        {
            if (maxHistory == 0)
            {
                return;
            }
            if (historyCount < maxHistory)
            {
                history[(historyStart + historyCount) % maxHistory] = row;
                historyCount++;
            }
            else
            {
                // full, the new row takes the place of the oldest one
                history[historyStart] = row;
                historyStart = (historyStart + 1) % maxHistory;
            }
        }
    }
}
