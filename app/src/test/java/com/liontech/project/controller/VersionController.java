package com.liontech.project.controller;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class VersionControllerTest {

    @Autowired
    private MockMvc mockMvc;

//    @Test
//    void versionEndpointReturnsOkAndVersionField() throws Exception {
//        mockMvc.perform(get("/api/version"))
//                .andExpect(status().isOk())
//                .andExpect(jsonPath("$.version").exists())
//                .andExpect(jsonPath("$.message").exists());
//    }

    @Test
    void versionEndpointReturnsOkAndVersionField() throws Exception {
        mockMvc.perform(get("/api/version"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.version").value("WRONG_VERSION_FOR_TEST"));
    }
}