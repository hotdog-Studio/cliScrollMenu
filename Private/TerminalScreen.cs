using System;
using System.Text;

namespace CliScrollMenu
{
    // The screen of a terminal, kept in memory. A program that runs on a pseudo console sends
    // text and escape codes. Feed takes those and this class keeps track of what the screen
    // looks like because of them: the characters, the cursor, and the rows that scrolled off
    // the top (the history). Nothing in here touches the real console.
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

        private const int DefaultColor = -1;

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

        public TerminalScreen(int columns, int rows, int maxHistory)
        {
            this.columns = Math.Max(1, columns);
            this.rows = Math.Max(1, rows);
            this.maxHistory = Math.Max(0, maxHistory);

            look = PlainLook();
            history = new Row[this.maxHistory];
            screen = new Row[this.rows];
            for (int r = 0; r < this.rows; r++)
            {
                screen[r] = new Row(this.columns, look);
            }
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

        private void Take(char c)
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

        private void Control(char c)
        {
            switch ((int)c)
            {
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
            else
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

        private void ScrollUp(int count)
        {
            for (int n = 0; n < count; n++)
            {
                // only what goes off the top of the screen is worth keeping
                if (scrollTop == 0)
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
