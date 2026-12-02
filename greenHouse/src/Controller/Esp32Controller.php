<?php

namespace App\Controller;

use App\Entity\Alert;
use App\Entity\Device;
use App\Entity\Measurement;
use App\Entity\Sensor;
use Doctrine\ORM\EntityManagerInterface;
use Symfony\Bundle\FrameworkBundle\Controller\AbstractController;
use Symfony\Component\HttpFoundation\JsonResponse;
use Symfony\Component\HttpFoundation\Request;
use Symfony\Component\Routing\Attribute\Route;

final class Esp32Controller extends AbstractController
{
    private const ALLOWED_SENSORS = [
        'temperature',
        'air_humidity',
        'light',
        'soil_moisture',
    ];

    #[Route(
        '/api/esp32/measurements',
        name: 'api_esp32_measurements',
        methods: ['POST'],
    )]
    public function receiveMeasurements(Request $request, EntityManagerInterface $em): JsonResponse
    {
        $data = json_decode($request->getContent(), true);

        if (!is_array($data) || !isset($data['deviceId'], $data['readings']) || !is_array($data['readings'])) {
            return new JsonResponse(['error' => 'Format JSON invalide'], 400);
        }

        $device = $em->getRepository(Device::class)->find($data['deviceId']);
        if (!$device) {
            return new JsonResponse(['error' => 'Appareil introuvable'], 404);
        }

        $token = $request->headers->get('X-Device-Token');
        if (!$token) {
            return new JsonResponse(['error' => 'Token manquant'], 401);
        }

        $tokenHash = hash('sha256', $token);
        if (!$device->getApiTokenHash() || !hash_equals($device->getApiTokenHash(), $tokenHash)) {
            return new JsonResponse(['error' => 'Token invalide'], 401);
        }

        if (!$device->isActive()) {
            return new JsonResponse(['error' => 'Appareil désactivé'], 403);
        }

        $sensorRepo = $em->getRepository(Sensor::class);
        $alertRepo = $em->getRepository(Alert::class);
        $now = new \DateTimeImmutable();
        $saved = 0;

        foreach ($data['readings'] as $reading) {
            if (!is_array($reading) || !isset($reading['sensor'], $reading['value']) || !is_numeric($reading['value'])) {
                return new JsonResponse(['error' => 'Lecture invalide'], 400);
            }

            $sensorType = (string) $reading['sensor'];
            if (!in_array($sensorType, self::ALLOWED_SENSORS, true)) {
                return new JsonResponse(['error' => "Type de capteur non autorisé : $sensorType"], 400);
            }

            $sensor = $sensorRepo->findOneBy([
                'device' => $device,
                'type' => $sensorType,
            ]);

            if (!$sensor) {
                return new JsonResponse(['error' => "Capteur introuvable : $sensorType"], 404);
            }

            $value = (float) $reading['value'];

            $measurement = new Measurement();
            $measurement->setSensor($sensor);
            $measurement->setValue($value);
            $measurement->setMeasuredAt($now);
            $measurement->setCreatedAt($now);
            $em->persist($measurement);

            // Vérification automatique des seuils avec anti-doublon (1 alerte non lue par capteur/type)
            $min = $sensor->getMinThreshold();
            $max = $sensor->getMaxThreshold();

            if (($max !== null && $value > $max) || ($min !== null && $value < $min)) {
                $isHigh = ($max !== null && $value > $max);
                $alertType = $isHigh ? 'THRESHOLD_HIGH' : 'THRESHOLD_LOW';

                $existingAlert = $alertRepo->findOneBy([
                    'sensor' => $sensor,
                    'type'   => $alertType,
                    'isRead' => false,
                ]);

                if (!$existingAlert) {
                    $alert = new Alert();
                    $alert->setSensor($sensor);
                    $alert->setType($alertType);
                    $alert->setMessage(sprintf(
                        '%s %s : %.1f %s (seuil : %s - %s)',
                        ucfirst($sensor->getType()),
                        $isHigh ? 'trop élevée' : 'trop basse',
                        $value,
                        $sensor->getUnit() ?? '',
                        $min ?? 'N/A',
                        $max ?? 'N/A'
                    ));
                    $alert->setIsRead(false);
                    $alert->setCreatedAt($now);
                    $em->persist($alert);
                }
            }

            $saved++;
        }

        $device->setLastSeenAt($now);
        $em->flush();

        return new JsonResponse([
            'status' => 'created',
            'saved' => $saved,
        ], 201);
    }
}