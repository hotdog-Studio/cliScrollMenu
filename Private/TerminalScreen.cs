using System;
using System.Collections.Generic;
using System.Globalization;
using System.Text;

namespace CliScrollMenu
{
    // The screen of a terminal, kept in memory. A program that runs on a pseudo console sends
    // text and escape codes. Feed takes those and this class keeps track of what the screen
    // looks like because of them: the characters, their colours, the cursor, and the rows that
    // scrolled off the top (the history). Nothing in here touches the real console.
    //
    // It knows the escape codes that console programs and the common terminal programs use.
    // One it does not know is read to its end and then dropped, so it never ends up on
    // screen as text.
    //
    // Lines are counted from the oldest row of the history, so the first row of the screen
    // itself is line number HistoryCount.
    public sealed class TerminalScreen
    {
        // How a cell is drawn, apart from its text. A colour is -1 for the default one, 0 to 255
        // for one of the 256 colours, and RgbColor plus the rgb value for one given as rgb
        private struct Look
        {
            public int Fore;
            public int Back;
            public bool Bold;
            public bool Underline;
            public bool Inverse;
        }

        private sealed class Row
        {
            // null is a cell nothing was written in. An empty string is the second half of a
            // character that is 2 cells wide, the character itself is in the cell before it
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
        private const int RgbColor = 0x1000000;
        private const char Esc = (char)27;
        // A letter with a few marks on it is writing. This many chars in one cell is something
        // else, and it would get slower with every mark
        private const int MaxCellLength = 32;

        private int columns;
        private int rows;
        private readonly int maxHistory;

        private Row[] screen;
        // the history is a ring, so dropping the oldest row does not move all the others
        private Row[] history;
        private int historyStart;
        private int historyCount;
        private long droppedCount;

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
        // for every number of the code: it had a colon in front and not a semicolon, which
        // makes it a part of the number before it
        private readonly List<bool> afterColon = new List<bool>();

        private bool cursorVisible = true;
        private bool autoWrap = true;
        private int savedRow;
        private int savedColumn;
        private Look savedLook;
        // Each of the 2 screens has a saved cursor of its own. This is the one of the screen
        // that is not in use
        private int otherSavedRow;
        private int otherSavedColumn;
        private Look otherSavedLook;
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
            otherSavedLook = look;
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

        // How many rows the history has let go of, because it was full or because the program
        // cleared it. Every one of them moved the lines that are left up by one
        public long DroppedCount
        {
            get { return droppedCount; }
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

        // The line as it has to be drawn: exactly as wide as the screen, with the escape codes for
        // its colours in it and all of them switched off again at the end. defaultColor is the
        // code for text the program gave no colour. A line that is not there is an empty row
        public string GetLineAnsi(int index, string defaultColor)
        {
            Row row = RowAt(index);
            StringBuilder text = new StringBuilder();
            Look last = PlainLook();

            // the wide character that was drawn last also filled the cell that is up now
            bool filled = false;

            for (int c = 0; c < columns; c++)
            {
                if (filled)
                {
                    filled = false;
                    continue;
                }

                string cell = null;
                Look cellLook = PlainLook();
                // a row of the history can be from before a resize and have another width
                if (row != null && c < row.Text.Length)
                {
                    cell = row.Text[c];
                    cellLook = row.Looks[c];
                }

                // Whatever was done to the row, it is drawn exactly as wide as the screen: half a
                // wide character is a space, and so is a wide one that has lost its other half
                // or would stick out of the row
                if (cell != null && cell.Length == 0)
                {
                    cell = null;
                }
                else if (cell != null && WidthOf(cell) == 2)
                {
                    if (c < columns - 1 && IsWide(row, c))
                    {
                        filled = true;
                    }
                    else
                    {
                        cell = null;
                    }
                }

                if (c == 0 || !SameLook(cellLook, last))
                {
                    AppendLook(text, cellLook, defaultColor);
                    last = cellLook;
                }
                text.Append(cell == null ? " " : cell);
            }

            text.Append(Esc).Append("[0m");
            return text.ToString();
        }

        // Everything the program left behind as plain text, the history first and then the
        // normal screen. A row that ran on into the next one is one line again. Spaces at the
        // end of a line and empty lines at the end are left out
        public string[] GetText()
        {
            Row[] last = alternate ? normalScreen : screen;
            List<string> lines = new List<string>();
            StringBuilder line = new StringBuilder();

            for (int i = 0; i < historyCount + last.Length; i++)
            {
                Row row = i < historyCount ? history[(historyStart + i) % maxHistory] : last[i - historyCount];

                int end = row.Text.Length;
                while (end > 0 && row.Text[end - 1] == null)
                {
                    end--;
                }
                for (int c = 0; c < end; c++)
                {
                    line.Append(row.Text[c] == null ? " " : row.Text[c]);
                }

                if (!row.Wrapped)
                {
                    lines.Add(line.ToString().TrimEnd());
                    line.Length = 0;
                }
            }
            if (line.Length > 0)
            {
                lines.Add(line.ToString().TrimEnd());
            }

            while (lines.Count > 0 && lines[lines.Count - 1].Length == 0)
            {
                lines.RemoveAt(lines.Count - 1);
            }
            return lines.ToArray();
        }

        // Gives the screen another size. Rows are cut off or filled up on the right. With fewer
        // rows the top ones go to the history until the row with the cursor fits, more rows
        // are added empty at the bottom
        public void Resize(int newColumns, int newRows)
        {
            newColumns = Math.Max(1, newColumns);
            newRows = Math.Max(1, newRows);
            if (newColumns == columns && newRows == rows)
            {
                return;
            }

            int drop = Math.Max(0, cursorRow - (newRows - 1));
            if (!alternate)
            {
                for (int r = 0; r < drop; r++)
                {
                    AddToHistory(screen[r]);
                }
            }
            screen = Fit(screen, drop, newColumns, newRows);
            if (normalScreen != null)
            {
                normalScreen = Fit(normalScreen, 0, newColumns, newRows);
            }

            columns = newColumns;
            rows = newRows;
            scrollTop = 0;
            scrollBottom = rows - 1;
            MoveTo(cursorRow - drop, cursorColumn);
            savedRow = Math.Min(savedRow, rows - 1);
            savedColumn = Math.Min(savedColumn, columns - 1);
        }

        // The rows of a screen from row skip on, made to fit another size
        private static Row[] Fit(Row[] from, int skip, int newColumns, int newRows)
        {
            Row[] made = new Row[newRows];
            for (int r = 0; r < newRows; r++)
            {
                Row row = new Row(newColumns, PlainLook());
                if (r + skip < from.Length)
                {
                    Row old = from[r + skip];
                    int keep = Math.Min(newColumns, old.Text.Length);
                    Array.Copy(old.Text, row.Text, keep);
                    Array.Copy(old.Looks, row.Looks, keep);
                    row.Wrapped = old.Wrapped;

                    // a wide character that got cut in half goes altogether
                    if (keep < old.Text.Length && old.Text[keep] != null && old.Text[keep].Length == 0)
                    {
                        row.Text[keep - 1] = null;
                    }
                }
                made[r] = row;
            }
            return made;
        }

        private static bool SameLook(Look a, Look b)
        {
            return a.Fore == b.Fore && a.Back == b.Back && a.Bold == b.Bold && a.Underline == b.Underline && a.Inverse == b.Inverse;
        }

        // The escape codes that make text look like this. Everything is switched off first, so
        // nothing of the cell before it is left over
        private static void AppendLook(StringBuilder text, Look look, string defaultColor)
        {
            text.Append(Esc).Append("[0m");
            if (look.Fore == DefaultColor)
            {
                text.Append(defaultColor);
            }
            else
            {
                AppendColor(text, look.Fore, 30, 90, 38);
            }
            if (look.Back != DefaultColor)
            {
                AppendColor(text, look.Back, 40, 100, 48);
            }
            if (look.Bold)
            {
                text.Append(Esc).Append("[1m");
            }
            if (look.Underline)
            {
                text.Append(Esc).Append("[4m");
            }
            if (look.Inverse)
            {
                text.Append(Esc).Append("[7m");
            }
        }

        // normal, bright and extended are the numbers the code starts at for text (30, 90, 38)
        // or for the background (40, 100, 48)
        private static void AppendColor(StringBuilder text, int color, int normal, int bright, int extended)
        {
            text.Append(Esc).Append('[');
            if (color >= RgbColor)
            {
                text.Append(extended).Append(";2;").Append((color >> 16) & 255).Append(';').Append((color >> 8) & 255).Append(';').Append(color & 255);
            }
            else if (color < 8)
            {
                text.Append(normal + color);
            }
            else if (color < 16)
            {
                text.Append(bright + color - 8);
            }
            else
            {
                text.Append(extended).Append(";5;").Append(color);
            }
            text.Append('m');
        }

        // True when the cell holds a character that also fills the cell after it
        private static bool IsWide(Row row, int column)
        {
            return row != null && column + 1 < row.Text.Length && row.Text[column] != null && row.Text[column].Length > 0
                && row.Text[column + 1] != null && row.Text[column + 1].Length == 0;
        }

        // The first and the last character of every run of wide characters, in order: CJK, and
        // the emoji a console draws 2 cells wide. Not every wide character there is
        private static readonly int[] WideRanges = new int[]
        {
            0x1100, 0x115F, 0x231A, 0x231B, 0x2329, 0x232A, 0x23E9, 0x23EC, 0x23F0, 0x23F0,
            0x23F3, 0x23F3, 0x25FD, 0x25FE, 0x2614, 0x2615, 0x2648, 0x2653, 0x267F, 0x267F,
            0x2693, 0x2693, 0x26A1, 0x26A1, 0x26AA, 0x26AB, 0x26BD, 0x26BE, 0x26C4, 0x26C5,
            0x26CE, 0x26CE, 0x26D4, 0x26D4, 0x26EA, 0x26EA, 0x26F2, 0x26F3, 0x26F5, 0x26F5,
            0x26FA, 0x26FA, 0x26FD, 0x26FD, 0x2705, 0x2705, 0x270A, 0x270B, 0x2728, 0x2728,
            0x274C, 0x274C, 0x274E, 0x274E, 0x2753, 0x2755, 0x2757, 0x2757, 0x2795, 0x2797,
            0x27B0, 0x27B0, 0x27BF, 0x27BF, 0x2B1B, 0x2B1C, 0x2B50, 0x2B50, 0x2B55, 0x2B55,
            0x2E80, 0x303E, 0x3040, 0xA4CF, 0xAC00, 0xD7A3, 0xF900, 0xFAFF, 0xFE30, 0xFE4F,
            0xFF00, 0xFF60, 0xFFE0, 0xFFE6,
            0x1F004, 0x1F004, 0x1F0CF, 0x1F0CF, 0x1F18E, 0x1F18E, 0x1F191, 0x1F19A,
            0x1F200, 0x1F202, 0x1F210, 0x1F23B, 0x1F240, 0x1F248, 0x1F250, 0x1F251,
            0x1F260, 0x1F265, 0x1F300, 0x1F320, 0x1F32D, 0x1F335, 0x1F337, 0x1F37C,
            0x1F37E, 0x1F393, 0x1F3A0, 0x1F3CA, 0x1F3CF, 0x1F3D3, 0x1F3E0, 0x1F3F0,
            0x1F3F4, 0x1F3F4, 0x1F3F8, 0x1F43E, 0x1F440, 0x1F440, 0x1F442, 0x1F4FC,
            0x1F4FF, 0x1F53D, 0x1F54B, 0x1F54E, 0x1F550, 0x1F567, 0x1F57A, 0x1F57A,
            0x1F595, 0x1F596, 0x1F5A4, 0x1F5A4, 0x1F5FB, 0x1F64F, 0x1F680, 0x1F6C5,
            0x1F6CC, 0x1F6CC, 0x1F6D0, 0x1F6D2, 0x1F6D5, 0x1F6D7, 0x1F6DC, 0x1F6DF,
            0x1F6EB, 0x1F6EC, 0x1F6F4, 0x1F6FC, 0x1F7E0, 0x1F7EB, 0x1F7F0, 0x1F7F0,
            0x1F90C, 0x1F93A, 0x1F93C, 0x1F945, 0x1F947, 0x1F9FF, 0x1FA70, 0x1FA7C,
            0x1FA80, 0x1FA89, 0x1FA8F, 0x1FAC6, 0x1FACE, 0x1FADC, 0x1FADF, 0x1FAE9,
            0x1FAF0, 0x1FAF8, 0x20000, 0x3FFFD
        };

        // How many cells a character takes: 2 for the wide ones (CJK, most emoji), 0 for one that
        // is drawn on top of the character before it, 1 for all the others
        private static int WidthOf(string text)
        {
            if (text.Length == 1 && text[0] < (char)0x300)
            {
                return 1;
            }

            UnicodeCategory category = CharUnicodeInfo.GetUnicodeCategory(text, 0);
            if (category == UnicodeCategory.NonSpacingMark || category == UnicodeCategory.EnclosingMark || category == UnicodeCategory.Format)
            {
                return 0;
            }

            int code = char.ConvertToUtf32(text, 0);
            for (int i = 0; i < WideRanges.Length; i += 2)
            {
                if (code < WideRanges[i])
                {
                    break;
                }
                if (code <= WideRanges[i + 1])
                {
                    return 2;
                }
            }
            return 1;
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
            if (c >= (char)0x80 && c <= (char)0x9F)
            {
                // The control characters above 127. Nothing sends them on purpose, and a
                // console that knows them takes them for the start of a code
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
            afterColon.Clear();
            int number = 0;
            bool colon = false;
            for (int i = 0; i < csiNumbers.Length; i++)
            {
                char c = csiNumbers[i];
                if (c == ';' || c == ':')
                {
                    numbers.Add(number);
                    afterColon.Add(colon);
                    colon = c == ':';
                    number = 0;
                }
                else if (number < 100000)
                {
                    number = number * 10 + (c - '0');
                }
            }
            numbers.Add(number);
            afterColon.Add(colon);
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
                case 'm':
                    SetLook(numbers);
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

        // Colours and attributes for the text that comes next
        private void SetLook(List<int> numbers)
        {
            for (int i = 0; i < numbers.Count; i++)
            {
                int n = numbers[i];
                // the numbers after this one that belong to it
                int parts = 0;
                while (i + parts + 1 < numbers.Count && afterColon[i + parts + 1])
                {
                    parts++;
                }
                if (parts > 0)
                {
                    SetLookInParts(numbers, i, parts);
                    i += parts;
                    continue;
                }

                if (n == 0)
                {
                    look = PlainLook();
                }
                else if (n == 1)
                {
                    look.Bold = true;
                }
                else if (n == 4)
                {
                    look.Underline = true;
                }
                else if (n == 7)
                {
                    look.Inverse = true;
                }
                else if (n == 22)
                {
                    look.Bold = false;
                }
                else if (n == 24)
                {
                    look.Underline = false;
                }
                else if (n == 27)
                {
                    look.Inverse = false;
                }
                else if (n >= 30 && n <= 37)
                {
                    look.Fore = n - 30;
                }
                else if (n == 39)
                {
                    look.Fore = DefaultColor;
                }
                else if (n >= 40 && n <= 47)
                {
                    look.Back = n - 40;
                }
                else if (n == 49)
                {
                    look.Back = DefaultColor;
                }
                else if (n >= 90 && n <= 97)
                {
                    look.Fore = n - 90 + 8;
                }
                else if (n >= 100 && n <= 107)
                {
                    look.Back = n - 100 + 8;
                }
                else if (n == 38 || n == 48 || n == 58)
                {
                    // one of the 256 colours (5;n) or an rgb colour (2;r;g;b) follows. 58 is the
                    // colour of the underline, that one is read and not used
                    int color;
                    int used = ExtendedColor(numbers, i + 1, out color);
                    if (used > 0 && n == 38)
                    {
                        look.Fore = color;
                    }
                    else if (used > 0 && n == 48)
                    {
                        look.Back = color;
                    }
                    i += used;
                }
            }
        }

        // A number with more numbers hanging on it with colons. That is the other way to write
        // a colour (38:5:n, 38:2:r:g:b or 38:2::r:g:b) and how an underline gets a style (4:3)
        private void SetLookInParts(List<int> numbers, int at, int parts)
        {
            int n = numbers[at];
            if (n == 4)
            {
                // style 0 is no underline, every other one is drawn as a plain underline
                look.Underline = numbers[at + 1] != 0;
                return;
            }
            if (n != 38 && n != 48)
            {
                return;
            }

            int color;
            if (numbers[at + 1] == 5 && parts >= 2)
            {
                color = Math.Min(255, numbers[at + 2]);
            }
            else if (numbers[at + 1] == 2 && parts >= 4)
            {
                // with 5 numbers the first is the colour space, which is always the same one
                int red = at + (parts >= 5 ? 3 : 2);
                color = RgbColor + ((numbers[red] & 255) << 16) + ((numbers[red + 1] & 255) << 8) + (numbers[red + 2] & 255);
            }
            else
            {
                return;
            }

            if (n == 38)
            {
                look.Fore = color;
            }
            else
            {
                look.Back = color;
            }
        }

        // Reads the colour that starts at a number of the code. Returns how many numbers it took,
        // 0 when there is no colour there
        private static int ExtendedColor(List<int> numbers, int at, out int color)
        {
            color = DefaultColor;
            if (at + 1 < numbers.Count && numbers[at] == 5)
            {
                color = Math.Min(255, numbers[at + 1]);
                return 2;
            }
            if (at + 3 < numbers.Count && numbers[at] == 2)
            {
                color = RgbColor + ((numbers[at + 1] & 255) << 16) + ((numbers[at + 2] & 255) << 8) + (numbers[at + 3] & 255);
                return 4;
            }
            return 0;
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

            // the saved cursor of this screen is put away and the one of the other comes out
            int row = savedRow;
            int column = savedColumn;
            Look saved = savedLook;
            savedRow = otherSavedRow;
            savedColumn = otherSavedColumn;
            savedLook = otherSavedLook;
            otherSavedRow = row;
            otherSavedColumn = column;
            otherSavedLook = saved;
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

        // What an empty cell looks like. It gets the background of the moment, so a program can
        // colour a row by erasing it
        private Look BlankLook()
        {
            Look blank = PlainLook();
            blank.Back = look.Back;
            return blank;
        }

        // Before a cell gets something else in it: when it is one half of a wide character the
        // other half has to go too, or half a character stays behind
        private void ClearWide(Row row, int column)
        {
            if (column < 0 || column >= columns || row.Text[column] == null)
            {
                return;
            }
            if (row.Text[column].Length == 0)
            {
                if (column > 0)
                {
                    row.Text[column - 1] = null;
                }
            }
            else if (IsWide(row, column))
            {
                row.Text[column + 1] = null;
            }
        }

        // Empties the cells from first to last of a row
        private void Erase(int row, int first, int last)
        {
            Row target = screen[row];
            first = Math.Max(0, first);
            last = Math.Min(columns - 1, last);
            ClearWide(target, first);
            ClearWide(target, last);
            for (int c = first; c <= last; c++)
            {
                target.Text[c] = null;
                target.Looks[c] = BlankLook();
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
                droppedCount += historyCount;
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
                screen[scrollBottom] = new Row(columns, BlankLook());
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
            otherSavedLook = look;
            otherSavedRow = 0;
            otherSavedColumn = 0;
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
            int width = WidthOf(text);
            if (width == 0)
            {
                PutOnTop(text);
                return;
            }
            if (width == 2 && columns < 2)
            {
                // there is no room for it anywhere
                return;
            }

            if (wrapPending)
            {
                screen[cursorRow].Wrapped = true;
                cursorColumn = 0;
                LineFeed();
            }
            if (width == 2 && cursorColumn == columns - 1)
            {
                // only one cell left on this row and it needs two
                if (autoWrap)
                {
                    screen[cursorRow].Wrapped = true;
                    cursorColumn = 0;
                    LineFeed();
                }
                else
                {
                    cursorColumn = columns - 2;
                }
            }

            Row row = screen[cursorRow];
            ClearWide(row, cursorColumn);
            row.Text[cursorColumn] = text;
            row.Looks[cursorColumn] = look;
            if (width == 2)
            {
                ClearWide(row, cursorColumn + 1);
                row.Text[cursorColumn + 1] = "";
                row.Looks[cursorColumn + 1] = look;
            }

            if (cursorColumn + width < columns)
            {
                cursorColumn += width;
            }
            else
            {
                cursorColumn = columns - 1;
                wrapPending = autoWrap;
            }
        }

        // An accent or another mark that is drawn on the character before the cursor
        private void PutOnTop(string mark)
        {
            Row row = screen[cursorRow];
            // with a full row the cursor is still on the last character, not after it
            int column = wrapPending ? cursorColumn : cursorColumn - 1;
            if (column > 0 && row.Text[column] != null && row.Text[column].Length == 0)
            {
                column--;
            }
            if (column >= 0 && row.Text[column] != null && row.Text[column].Length > 0 && row.Text[column].Length + mark.Length <= MaxCellLength)
            {
                row.Text[column] += mark;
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
                screen[scrollTop] = new Row(columns, BlankLook());
            }
        }

        private void ScrollUp(int count)
        {
            // after as many as the scroll region has rows they are all empty
            count = Math.Min(count, scrollBottom - scrollTop + 1);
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
                screen[scrollBottom] = new Row(columns, BlankLook());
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
                droppedCount++;
            }
        }
    }
}
