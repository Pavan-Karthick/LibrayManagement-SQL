


CREATE TABLE Authors (
  author_id INT PRIMARY KEY,
  name VARCHAR(120) NOT NULL,
  country VARCHAR(80)
);

CREATE TABLE Books (
  book_id INT PRIMARY KEY,
  title VARCHAR(255) NOT NULL,
  genre VARCHAR(60),
  published_year INT CHECK (published_year >= 1500 AND published_year <= YEAR(CURDATE())),
  isbn VARCHAR(20) UNIQUE
);


CREATE TABLE Books_Authors (
  book_id INT NOT NULL,
  author_id INT NOT NULL,
  PRIMARY KEY (book_id, author_id),
  FOREIGN KEY (book_id) REFERENCES Books(book_id),
  FOREIGN KEY (author_id) REFERENCES Authors(author_id)
);

CREATE TABLE Branches (
  branch_id INT PRIMARY KEY,
  name VARCHAR(120) NOT NULL,
  city VARCHAR(80) NOT NULL
);

-- Copies per branch
CREATE TABLE Inventory (
  branch_id INT NOT NULL,
  book_id INT NOT NULL,
  total_copies INT NOT NULL CHECK (total_copies >= 0),
  available_copies INT NOT NULL CHECK (available_copies >= 0 AND available_copies <= total_copies),
  PRIMARY KEY (branch_id, book_id),
  FOREIGN KEY (branch_id) REFERENCES Branches(branch_id),
  FOREIGN KEY (book_id) REFERENCES Books(book_id)
);

CREATE TABLE Members (
  member_id INT PRIMARY KEY,
  full_name VARCHAR(120) NOT NULL,
  email VARCHAR(160) UNIQUE,
  join_date DATE NOT NULL,
  status ENUM('ACTIVE','SUSPENDED') DEFAULT 'ACTIVE'
);

CREATE TABLE Loans (
  loan_id INT PRIMARY KEY,
  member_id INT NOT NULL,
  branch_id INT NOT NULL,
  book_id INT NOT NULL,
  borrow_date DATE NOT NULL,
  due_date DATE NOT NULL,
  return_date DATE NULL,
  FOREIGN KEY (member_id) REFERENCES Members(member_id),
  FOREIGN KEY (branch_id) REFERENCES Branches(branch_id),
  FOREIGN KEY (book_id) REFERENCES Books(book_id),
  CHECK (due_date >= borrow_date)
);

CREATE TABLE Reservations (
  reservation_id INT PRIMARY KEY,
  member_id INT NOT NULL,
  branch_id INT NOT NULL,
  book_id INT NOT NULL,
  reservation_date DATE NOT NULL,
  status ENUM('ACTIVE','FULFILLED','CANCELLED') DEFAULT 'ACTIVE',
  FOREIGN KEY (member_id) REFERENCES Members(member_id),
  FOREIGN KEY (branch_id) REFERENCES Branches(branch_id),
  FOREIGN KEY (book_id) REFERENCES Books(book_id)
);


CREATE INDEX idx_books_genre ON Books(genre);
CREATE INDEX idx_inventory_available ON Inventory(branch_id, book_id, available_copies);
CREATE INDEX idx_loans_member ON Loans(member_id, return_date);
CREATE INDEX idx_reservations_active ON Reservations(book_id, status, reservation_date);

--  data


INSERT INTO Authors VALUES
(1,'George Orwell','UK'),
(2,'J.R.R. Tolkien','UK'),
(3,'Harper Lee','USA'),
(4,'Yuval Noah Harari','Israel');

INSERT INTO Books VALUES
(1,'1984','Dystopian',1949,'ISBN-1984-GO'),
(2,'To Kill a Mockingbird','Classic',1960,'ISBN-TKAM-HL'),
(3,'The Hobbit','Fantasy',1937,'ISBN-HOB-TK'),
(4,'Sapiens','Non-fiction',2011,'ISBN-SAP-YNH');

INSERT INTO Books_Authors VALUES
(1,1),(2,3),(3,2),(4,4);

INSERT INTO Branches VALUES
(1,'Central Library','Bengaluru'),
(2,'North Branch','Hyderabad');

INSERT INTO Inventory VALUES
(1,1,5,5),(1,2,3,3),(1,3,4,4),(1,4,2,2),
(2,1,3,3),(2,3,2,2),(2,4,2,2);

INSERT INTO Members VALUES
(1,'Alice Johnson','alice@example.com','2024-01-15','ACTIVE'),
(2,'Bob Smith','bob@example.com','2024-02-10','ACTIVE'),
(3,'Charlie Brown','charlie@example.com','2024-03-05','ACTIVE');


INSERT INTO Loans VALUES
(1001,1,1,1,'2025-07-01','2025-07-15',NULL),
(1002,2,1,3,'2025-07-03','2025-07-17','2025-07-18'),
(1003,3,2,1,'2025-07-05','2025-07-19',NULL);

INSERT INTO Reservations VALUES
(1,2,1,1,'2025-07-22','ACTIVE'),
(2,1,2,2,'2025-07-24','CANCELLED');

-- Views


-- Overdue loans 
CREATE OR REPLACE VIEW v_overdue_loans AS
SELECT
  l.loan_id, l.member_id, m.full_name, l.book_id, b.title,
  l.borrow_date, l.due_date, l.return_date,
  DATEDIFF(COALESCE(l.return_date, CURDATE()), l.due_date) AS days_overdue
FROM Loans l
JOIN Members m ON m.member_id = l.member_id
JOIN Books b   ON b.book_id = l.book_id
WHERE (l.return_date IS NULL AND l.due_date < CURDATE())
   OR (l.return_date IS NOT NULL AND l.return_date > l.due_date);

-- Inventory snapshot with titles
CREATE OR REPLACE VIEW v_inventory_snapshot AS
SELECT br.name AS branch, b.title, i.total_copies, i.available_copies
FROM Inventory i
JOIN Branches br ON br.branch_id = i.branch_id
JOIN Books b     ON b.book_id   = i.book_id;


DELIMITER //
CREATE PROCEDURE sp_borrow_book_simple(
  IN p_loan_id INT,
  IN p_member_id INT,
  IN p_branch_id INT,
  IN p_book_id INT,
  IN p_borrow_date DATE
)
BEGIN
  INSERT INTO Loans (loan_id, member_id, branch_id, book_id, borrow_date, due_date, return_date)
  VALUES (p_loan_id, p_member_id, p_branch_id, p_book_id, p_borrow_date, DATE_ADD(p_borrow_date, INTERVAL 14 DAY), NULL);
END;
//
DELIMITER ;

CALL sp_borrow_book_simple(1004, 1, 1, 2, '2025-07-26');

--queries 


-- Q1: Overdue report
SELECT * FROM v_overdue_loans ORDER BY days_overdue DESC;

-- Q2: Top borrowed books
SELECT b.title, COUNT(*) AS borrow_count
FROM Loans l
JOIN Books b ON b.book_id = l.book_id
GROUP BY b.title
ORDER BY borrow_count DESC;

-- Q3: Active reservations queue for a book
SELECT r.reservation_id, m.full_name, r.reservation_date
FROM Reservations r
JOIN Members m ON m.member_id = r.member_id
WHERE r.book_id = 1 AND r.status = 'ACTIVE'
ORDER BY r.reservation_date ASC;

-- Q4: Members with no current loans
SELECT m.full_name
FROM Members m
LEFT JOIN Loans l ON l.member_id = m.member_id AND l.return_date IS NULL
WHERE l.loan_id IS NULL;

-- Q5: Inventory at a branch for a specific title
SELECT * FROM v_inventory_snapshot
WHERE branch = 'Central Library' AND title = '1984';
