<?php
session_start();
session_destroy();
header('Location: /soc/pages/login.php');
exit;