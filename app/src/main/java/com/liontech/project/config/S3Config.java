package com.liontech.project.config;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import software.amazon.awssdk.auth.credentials.AwsBasicCredentials;
import software.amazon.awssdk.auth.credentials.StaticCredentialsProvider;
import software.amazon.awssdk.regions.Region;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.S3ClientBuilder;

import java.net.URI;

@Configuration
public class S3Config {

    @Value("${storage.s3.endpoint:}")
    private String endpoint;

    @Value("${storage.s3.region:}")
    private String region;

    @Value("${storage.s3.access-key:}")
    private String accessKey;

    @Value("${storage.s3.secret-key:}")
    private String secretKey;

    @Value("${storage.s3.path-style-access:true:}")
    private boolean pathStyleAccess;
    // AWS S3 기본 방식(Virtual-Hosted Style)은 http://lab-uploads.localhost:9000/file.txt처럼 버킷을 서브도메인으로 호출합니다.
    // 로컬 PC에는 lab-uploads.localhost DNS가 없으므로 UnknownHostException이 발생합니다.
    // forcePathStyle(true)를 켜면 http://localhost:9000/lab-uploads/file.txt 경로 형식으로 요청해 로컬 MinIO에서 정상 동작합니다.

    @Bean
    public S3Client s3Client() {
        S3ClientBuilder builder = S3Client.builder()
                .region(Region.of(region))
                .credentialsProvider(StaticCredentialsProvider.create(
                        AwsBasicCredentials.create(accessKey, secretKey)))
                .forcePathStyle(pathStyleAccess);
        if (endpoint != null && !endpoint.isBlank()) {
            builder.endpointOverride(URI.create(endpoint));
        }
        return builder.build();
    }


}
