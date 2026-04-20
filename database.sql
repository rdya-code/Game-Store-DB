-- Create database
CREATE DATABASE GameStoreDB;
GO

USE GameStoreDB;
GO

-- Create Users table
CREATE TABLE Users (
    UserID INT PRIMARY KEY IDENTITY(1,1),
    Name NVARCHAR(100) NOT NULL,
    Email NVARCHAR(100) UNIQUE NOT NULL,
    Password NVARCHAR(100) NOT NULL,
    Role NVARCHAR(20) NOT NULL DEFAULT 'Customer',
    CreatedAt DATETIME DEFAULT GETDATE()
);
GO

-- Create Games table
CREATE TABLE Games (
    GameID INT PRIMARY KEY IDENTITY(1,1),
    Title NVARCHAR(100) NOT NULL,
    Description NVARCHAR(MAX),
    Price DECIMAL(10, 2) NOT NULL,
    Genre NVARCHAR(50),
    Platform NVARCHAR(50),
    StockQty INT DEFAULT 0,
    ImageURL NVARCHAR(255),
    Rating DECIMAL(3, 1) DEFAULT 0,
    CreatedAt DATETIME DEFAULT GETDATE()
);
GO

-- Create Cart table
CREATE TABLE Cart (
    CartID INT PRIMARY KEY IDENTITY(1,1),
    UserID INT FOREIGN KEY REFERENCES Users(UserID),
    GameID INT FOREIGN KEY REFERENCES Games(GameID),
    Quantity INT NOT NULL DEFAULT 1,
    CreatedAt DATETIME DEFAULT GETDATE()
);
GO

-- Create Reviews table
CREATE TABLE Reviews (
    ReviewID INT PRIMARY KEY IDENTITY(1,1),
    UserID INT FOREIGN KEY REFERENCES Users(UserID),
    GameID INT FOREIGN KEY REFERENCES Games(GameID),
    Rating INT NOT NULL CHECK (Rating >= 1 AND Rating <= 5),
    Comment NVARCHAR(MAX),
    CreatedAt DATETIME DEFAULT GETDATE()
);
GO

-- Create Orders table
CREATE TABLE Orders (
    OrderID INT PRIMARY KEY IDENTITY(1,1),
    UserID INT FOREIGN KEY REFERENCES Users(UserID),
    TotalAmount DECIMAL(10, 2) NOT NULL,
    Status NVARCHAR(20) DEFAULT 'Processing',
    ShippingAddress NVARCHAR(MAX),
    CreatedAt DATETIME DEFAULT GETDATE()
);
GO

-- Create OrderItems table
CREATE TABLE OrderItems (
    OrderItemID INT PRIMARY KEY IDENTITY(1,1),
    OrderID INT FOREIGN KEY REFERENCES Orders(OrderID),
    GameID INT FOREIGN KEY REFERENCES Games(GameID),
    Quantity INT NOT NULL,
    Price DECIMAL(10, 2) NOT NULL
);
GO

-- Insert default admin user
INSERT INTO Users (Name, Email, Password, Role)
VALUES ('Admin', 'admin@gamestore.com', 'admin123', 'Admin');
GO

-- Insert sample games
INSERT INTO Games (Title, Description, Price, Genre, Platform, StockQty, ImageURL, Rating)
VALUES 
('Cyberpunk 2077', 'An open-world action-adventure story set in Night City', 59.99, 'RPG', 'PC', 50, '/images/cyberpunk.jpg', 4.5),
('The Witcher 3', 'A story-driven open world RPG', 39.99, 'RPG', 'PC', 75, '/images/witcher3.jpg', 4.8),
('Red Dead Redemption 2', 'An epic tale of life in America''s unforgiving heartland', 49.99, 'Action', 'PlayStation', 60, '/images/rdr2.jpg', 4.7),
('FIFA 23', 'The latest installment in the FIFA series', 54.99, 'Sports', 'Xbox', 100, '/images/fifa23.jpg', 4.2),
('Elden Ring', 'A new fantasy action-RPG', 59.99, 'RPG', 'PC', 45, '/images/eldenring.jpg', 4.9);
GO

-- Create stored procedures

-- User authentication
CREATE PROCEDURE sp_AuthenticateUser
    @Email NVARCHAR(100),
    @Password NVARCHAR(100)
AS
BEGIN
    SELECT UserID, Name, Email, Role
    FROM Users
    WHERE Email = @Email AND Password = @Password;
END;
GO

CREATE TRIGGER trg_UpdateStockAfterOrder
ON OrderItems
AFTER INSERT
AS
BEGIN
    UPDATE g
    SET g.StockQty = g.StockQty - i.Quantity
    FROM Games g
    INNER JOIN inserted i ON g.GameID = i.GameID;
END;
GO
CREATE TRIGGER trg_PreventUserDeletionWithActiveOrders
ON Users
INSTEAD OF DELETE
AS
BEGIN
    IF EXISTS (SELECT 1 FROM Orders WHERE UserID IN (SELECT UserID FROM deleted))
    BEGIN
        PRINT 'Cannot delete user with active orders.';
    END
    ELSE
    BEGIN
        DELETE FROM Users WHERE UserID IN (SELECT UserID FROM deleted);
    END
END;
GO

  CREATE VIEW vw_ActiveOrders AS
SELECT o.OrderID, o.UserID, u.Name AS UserName, o.TotalAmount, o.Status, o.ShippingAddress, o.OrderDate
FROM Orders o
JOIN Users u ON o.UserID = u.UserID
WHERE o.Status = 'Processing' OR o.Status = 'Pending';
GO

CREATE VIEW vw_CartItems AS
SELECT c.CartID, c.UserID, u.Name AS UserName, c.GameID, g.Title AS GameTitle, g.Price, c.Quantity, c.CreatedAt
FROM Cart c
JOIN Users u ON c.UserID = u.UserID
JOIN Games g ON c.GameID = g.GameID;
GO

CREATE INDEX idx_Games_Genre ON Games (Genre);
GO

CREATE INDEX idx_Orders_UserID ON Orders (UserID);
GO

CREATE INDEX idx_Reviews_GameID ON Reviews (GameID);
GO


-- Add game
CREATE PROCEDURE sp_AddGame
    @Title NVARCHAR(100),
    @Description NVARCHAR(MAX),
    @Price DECIMAL(10, 2),
    @Genre NVARCHAR(50),
    @Platform NVARCHAR(50),
    @StockQty INT,
    @ImageURL NVARCHAR(255)
AS
BEGIN
    INSERT INTO Games (Title, Description, Price, Genre, Platform, StockQty, ImageURL)
    VALUES (@Title, @Description, @Price, @Genre, @Platform, @StockQty, @ImageURL);
    
    SELECT SCOPE_IDENTITY() AS GameID;
END;
GO

-- Update game
CREATE PROCEDURE sp_UpdateGame
    @GameID INT,
    @Title NVARCHAR(100),
    @Description NVARCHAR(MAX),
    @Price DECIMAL(10, 2),
    @Genre NVARCHAR(50),
    @Platform NVARCHAR(50),
    @StockQty INT,
    @ImageURL NVARCHAR(255)
AS
BEGIN
    UPDATE Games
    SET Title = @Title,
        Description = @Description,
        Price = @Price,
        Genre = @Genre,
        Platform = @Platform,
        StockQty = @StockQty,
        ImageURL = @ImageURL
    WHERE GameID = @GameID;
END;
GO

-- Delete game
CREATE PROCEDURE sp_DeleteGame
    @GameID INT
AS
BEGIN
    DELETE FROM Games WHERE GameID = @GameID;
END;
GO

-- Add to cart
CREATE PROCEDURE sp_AddToCart
    @UserID INT,
    @GameID INT,
    @Quantity INT
AS
BEGIN
    IF EXISTS (SELECT 1 FROM Cart WHERE UserID = @UserID AND GameID = @GameID)
    BEGIN
        UPDATE Cart
        SET Quantity = Quantity + @Quantity
        WHERE UserID = @UserID AND GameID = @GameID;
    END
    ELSE
    BEGIN
        INSERT INTO Cart (UserID, GameID, Quantity)
        VALUES (@UserID, @GameID, @Quantity);
    END
END;
GO

-- Get cart items
CREATE PROCEDURE sp_GetCartItems
    @UserID INT
AS
BEGIN
    SELECT c.CartID, c.GameID, g.Title, g.Price, g.ImageURL, c.Quantity
    FROM Cart c
    JOIN Games g ON c.GameID = g.GameID
    WHERE c.UserID = @UserID;
END;
GO

-- Add review
CREATE PROCEDURE sp_AddReview
    @UserID INT,
    @GameID INT,
    @Rating INT,
    @Comment NVARCHAR(MAX)
AS
BEGIN
    INSERT INTO Reviews (UserID, GameID, Rating, Comment)
    VALUES (@UserID, @GameID, @Rating, @Comment);
    
    -- Update game rating
    UPDATE Games
    SET Rating = (
        SELECT AVG(CAST(Rating AS DECIMAL(3,1)))
        FROM Reviews
        WHERE GameID = @GameID
    )
    WHERE GameID = @GameID;
END;
GO

-- Create order
CREATE PROCEDURE sp_CreateOrder
    @UserID INT,
    @TotalAmount DECIMAL(10, 2),
    @ShippingAddress NVARCHAR(MAX)
AS
BEGIN
    DECLARE @OrderID INT;
    
    -- Create order
    INSERT INTO Orders (UserID, TotalAmount, ShippingAddress)
    VALUES (@UserID, @TotalAmount, @ShippingAddress);
    
    SET @OrderID = SCOPE_IDENTITY();
    
    -- Move items from cart to order items
    INSERT INTO OrderItems (OrderID, GameID, Quantity, Price)
    SELECT @OrderID, c.GameID, c.Quantity, g.Price
    FROM Cart c
    JOIN Games g ON c.GameID = g.GameID
    WHERE c.UserID = @UserID;
    
    -- Update game stock
    UPDATE g
    SET g.StockQty = g.StockQty - c.Quantity
    FROM Games g
    JOIN Cart c ON g.GameID = c.GameID
    WHERE c.UserID = @UserID;
    
    -- Clear cart
    DELETE FROM Cart WHERE UserID = @UserID;
    
    SELECT @OrderID AS OrderID;
END;
GO 