import express from 'express';
import healthController from '../controllers/health.controller.js';

const router = express.Router();

// Página de prueba (servida desde /public)
router.get('/', (req, res) => {
    res.redirect('/test.html');
});

// Ruta de salud del servidor
router.get('/health', healthController.getHealth);

// Endpoint para obtener usuarios activos
router.get('/active-users', healthController.getActiveUsers);

// ✅ NUEVO: Endpoint para debug detallado de conexiones y salas
router.get('/debug/connections', healthController.getConnectionStatus);

export default router;
