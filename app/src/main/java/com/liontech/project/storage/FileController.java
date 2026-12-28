package com.liontech.project.storage;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import software.amazon.awssdk.core.sync.RequestBody;
import org.springframework.web.multipart.MultipartFile;
import software.amazon.awssdk.core.ResponseBytes;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.model.*;

import java.io.IOException;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/files")
public class FileController {

    private final S3Client s3Client;
    private final String bucket;

    // bucket: String은 타입만으로 무엇인지 알 수 없으므로
    // @Value로 "application.yml의 storage.s3.bucket 값"이라고 위치 지정
    public FileController(S3Client s3Client,
                          @Value("${storage.s3.bucket}") String bucket) {   // application.yml의 값
        this.s3Client = s3Client;
        this.bucket = bucket;
    }

    @PostMapping("/upload")
    public Map<String, String> upload(@RequestParam("file") MultipartFile file) throws IOException {
        // 저장할 이름(Key) 만들기: 랜덤UUID-원래파일명 -> 같은 이름의 파일을 여러 번 올려도 서로 덮어쓰지 않게 하기 위함
        String key = UUID.randomUUID() + "-" + file.getOriginalFilename();
        // 업로드 요청서 (빌더 패턴: 필요한 값만 체인으로 채우고 build())
        PutObjectRequest req = PutObjectRequest.builder()
                .bucket(bucket)                         // 어느 창고 칸에
                .key(key)                               // 어떤 번호표로
                .contentType(file.getContentType())     // 파일 종류 -> 다운로드 때 다시 사용
                .build();
        // 실제 업로드
        //   RequestBody.fromInputStream(스트림, 크기)
        //   → 파일 전체를 메모리에 올리지 않고 조금씩 흘려보내며(stream) 전송
        //   → S3는 업로드할 크기를 미리 알아야 해서 file.getSize()를 함께 넘김
        s3Client.putObject(req, RequestBody.fromInputStream(file.getInputStream(), file.getSize()));
        // 어디에 어떤 이름으로 저장됐는지 JSON으로 응답
        return Map.of("bucket", bucket, "key", key);
    }

    @GetMapping
    public List<String> list() {
        return s3Client.listObjectsV2(ListObjectsV2Request.builder().bucket(bucket).build())
                // 객체 정보 목록
                .contents()
                .stream()
                //각 객체에서 key(이름)만 꺼냄
                .map(S3Object::key)
                .toList();
    }

    @GetMapping("/{key}")
    public ResponseEntity<byte[]> download(@PathVariable String key) { // @PathVariable : 주소의 {key} 자리에 들어온 값을 변수로 받음
        // 파일 내용을 통째로 byte[]로 받아 옴
        // 파일 전체가 서버 메모리에 올라감 -> 큰 파일에는 부적합
        ResponseBytes<GetObjectResponse> obj = s3Client.getObjectAsBytes(
                GetObjectRequest.builder().bucket(bucket).key(key).build());
        // 업로드할 때 저장해 둔 파일 종류
        String ct = obj.response().contentType();
        return ResponseEntity.ok()
                // Content-Disposition: attachment → 브라우저가 화면에 띄우지 않고 "다운로드"로 처리
                //   filename="..." → 저장될 파일 이름 제안
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=\"" + key + "\"")
                // 저장된 종류가 있으면 그대로, 없으면 "알 수 없는 바이너리"(application/octet-stream)
                .contentType(ct != null ? MediaType.parseMediaType(ct) : MediaType.APPLICATION_OCTET_STREAM)
                .body(obj.asByteArray()); // 파일 내용
    }

}
