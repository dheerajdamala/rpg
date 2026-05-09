const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const { logger } = require('./config/logger');

// Routes
const authRoutes = require('./routes/auth.routes');
const userRoutes = require('./routes/user.routes');
const taskRoutes = require('./routes/task.routes');
const characterRoutes = require('./routes/character.routes');
const inventoryRoutes = require('./routes/inventory.routes');
const leaderboardRoutes = require('./routes/leaderboard.routes');
const aiRoutes = require('./routes/ai.routes');

// Middleware
const { verifyToken } = require('./middleware/auth');
const errorHandler = require('./middleware/errorHandler');

const app = express();

// Security & parsing
app.use(helmet());
app.use(cors({ origin: '*' }));
app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ extended: true }));

// Rate limiting
const limiter = rateLimit({
  windowMs: 15 * 60 * 1000, // 15 minutes
  max: 100,
  message: { error: 'Too many requests, please try again later.' }
});
app.use(limiter);

// Request logging
app.use((req, res, next) => {
  logger.info(`${req.method} ${req.path}`);
  next();
});

// Health check (public)
app.get('/health', (req, res) => {
  res.json({ status: 'ok', game: 'Real Life RPG', version: '1.0.0' });
});

// Public routes
app.use('/api/auth', authRoutes);

// Protected routes (require Firebase token)
app.use('/api/users', verifyToken, userRoutes);
app.use('/api/tasks', verifyToken, taskRoutes);
app.use('/api/character', verifyToken, characterRoutes);
app.use('/api/inventory', verifyToken, inventoryRoutes);
app.use('/api/leaderboard', verifyToken, leaderboardRoutes);
app.use('/api/ai', verifyToken, aiRoutes);

// Error handler
app.use(errorHandler);

module.exports = app;
