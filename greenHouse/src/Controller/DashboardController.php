<?php

namespace App\Controller;

use App\Repository\AlertRepository;
use App\Repository\MeasurementRepository;
use App\Repository\SensorRepository;
use Doctrine\ORM\EntityManagerInterface;
use Symfony\Bundle\FrameworkBundle\Controller\AbstractController;
use Symfony\Component\HttpFoundation\JsonResponse;
use Symfony\Component\HttpFoundation\Request;
use Symfony\Component\Routing\Attribute\Route;

#[Route('/api')]
class DashboardController extends AbstractController
{
    // 1. Endpoint DevOps (Docker / Kubernetes / CI-CD healthcheck)
    #[Route('/health', name: 'api_health', methods: ['GET'])]
    public function health(EntityManagerInterface $em): JsonResponse
    {
        try {
            $em->getConnection()->executeQuery('SELECT 1');
            return $this->json(['status' => 'ok', 'database' => 'connected']);
        } catch (\Throwable $e) {
            return $this->json(['status' => 'error', 'database' => 'disconnected'], 503);
        }
    }

    // 2. Dernières valeurs de tous les capteurs (Cartes du Dashboard Front)
    #[Route('/dashboard/latest', name: 'api_sensors_latest', methods: ['GET'])]
    public function latest(SensorRepository $sensorRepo, MeasurementRepository $measurementRepo): JsonResponse
    {
        $sensors = $sensorRepo->findAll();
        $result = [];

        foreach ($sensors as $sensor) {
            $last = $measurementRepo->findOneBy(
                ['sensor' => $sensor],
                ['measuredAt' => 'DESC']
            );

            $value = $last?->getValue();
            $min = $sensor->getMinThreshold();
            $max = $sensor->getMaxThreshold();

            $status = 'normal';
            if ($value !== null) {
                if ($max !== null && $value > $max) {
                    $status = 'high';
                } elseif ($min !== null && $value < $min) {
                    $status = 'low';
                }
            }

            $result[] = [
                'id'           => $sensor->getId(),
                'type'         => $sensor->getType(),
                'unit'         => $sensor->getUnit(),
                'minThreshold' => $min,
                'maxThreshold' => $max,
                'value'        => $value,
                'status'       => $status,
                'measuredAt'   => $last?->getMeasuredAt()?->format(\DateTimeInterface::ATOM),
            ];
        }

        return $this->json($result);
    }

   // 3. Historique d'un capteur pour les courbes (ex: /api/dashboard/history?sensor=temperature&limit=50)
    #[Route('/dashboard/history', name: 'api_measurements_history', methods: ['GET'])]

    public function history(
        Request $request,
        SensorRepository $sensorRepo,
        MeasurementRepository $measurementRepo
    ): JsonResponse {
        $type = $request->query->get('sensor');
        $limit = min(500, max(1, (int) $request->query->get('limit', 50)));

        if (!$type) {
            return $this->json(['error' => 'Le paramètre ?sensor= est obligatoire'], 400);
        }

        $sensor = $sensorRepo->findOneBy(['type' => $type]);
        if (!$sensor) {
            return $this->json(['error' => 'Capteur introuvable'], 404);
        }

        $measurements = $measurementRepo->findBy(
            ['sensor' => $sensor],
            ['measuredAt' => 'DESC'],
            $limit
        );

        // Remettre dans l'ordre chronologique pour les graphiques
        $data = array_map(fn($m) => [
            'value'      => $m->getValue(),
            'measuredAt' => $m->getMeasuredAt()->format(\DateTimeInterface::ATOM),
        ], array_reverse($measurements));

        return $this->json([
            'sensor' => $sensor->getType(),
            'unit'   => $sensor->getUnit(),
            'count'  => count($data),
            'data'   => $data,
        ]);
    }

    // 4. Liste des alertes pour le Front
    #[Route('/alerts', name: 'api_alerts_list', methods: ['GET'])]
    public function alerts(AlertRepository $alertRepo): JsonResponse
    {
        $alerts = $alertRepo->findBy([], ['createdAt' => 'DESC'], 30);

        $data = array_map(fn($a) => [
            'id'        => $a->getId(),
            'sensor'    => $a->getSensor()?->getType(),
            'type'      => $a->getType(),
            'message'   => $a->getMessage(),
            'isRead'    => $a->isRead(),
            'createdAt' => $a->getCreatedAt()->format(\DateTimeInterface::ATOM),
        ], $alerts);

        return $this->json($data);
    }

    // 5. Marquer une alerte comme lue depuis le Front
    #[Route('/alerts/{id}/read', name: 'api_alert_read', methods: ['PATCH'])]
    public function markAlertAsRead(int $id, AlertRepository $alertRepo, EntityManagerInterface $em): JsonResponse
    {
        $alert = $alertRepo->find($id);
        if (!$alert) {
            return $this->json(['error' => 'Alerte introuvable'], 404);
        }

        $alert->setIsRead(true);
        $em->flush();

        return $this->json(['status' => 'updated', 'id' => $id]);
    }
}