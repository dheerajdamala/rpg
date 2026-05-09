require('dotenv').config();
const app = require('./app');
const { logger } = require('./config/logger');
const { startCronJobs } = require('./jobs/cronJobs');

const PORT = process.env.PORT || 3000;

app.listen(PORT, () => {
  logger.info(`🚀 Real Life RPG Backend running on port ${PORT}`);
  logger.info(`📱 Environment: ${process.env.NODE_ENV}`);
  startCronJobs();
});
