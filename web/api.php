<?php
@set_time_limit(0);
header('Content-Type: application/json; charset=utf-8');

$input = file_get_contents('php://input');
$tmp = tempnam(sys_get_temp_dir(), 'pv_');
file_put_contents($tmp, $input);

$url = 'https://surendragrover--pranavaidya-gpu-server-pranavaidyagpu-consult.us-east.modal.run';
$cmd = 'curl -s -m 180 -X POST ' . escapeshellarg($url) . ' -H "Content-Type: application/json" --data-binary @' . escapeshellarg($tmp);
$out = shell_exec($cmd);
@unlink($tmp);

if (!$out) {
    http_response_code(502);
    echo json_encode(['error' => 'PranaVaidya is still thinking, please try again']);
} else {
    echo $out;
}
