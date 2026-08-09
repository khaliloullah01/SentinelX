<?php

class Connexion {
    private static ?PDO $instance = null;

    public static function getInstance(): PDO {
        if (self::$instance === null) {
            $host     = 'localhost';
            $port     = '5432';
            $dbname   = 'soc_db';
            $user     = 'postgres';
            $password = 'Postgres@2026'; 

            try {
                self::$instance = new PDO(
                    "pgsql:host=$host;port=$port;dbname=$dbname",
                    $user,
                    $password,
                    [
                        PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
                        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
                        PDO::ATTR_EMULATE_PREPARES   => false,
                    ]
                );
            } catch (PDOException $e) {
                
                die(json_encode([
                    'erreur' => 'Connexion base de données impossible',
                    'detail' => $e->getMessage()
                ]));
            }
        }
        return self::$instance;
    }

    
    
    public static function activerRLS(string $analysteId): void {
        $pdo = self::getInstance();
        $stmt = $pdo->prepare(
            "SELECT set_config('app.analyste_id', :uuid, false)"
        );
        $stmt->execute([':uuid' => $analysteId]);
    }

    // Empêche le clonage (Singleton)
    private function __clone() {}
}