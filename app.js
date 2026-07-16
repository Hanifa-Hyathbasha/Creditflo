const express = require('express');
const path = require('path');
 
const dotenv = require('dotenv');
const sql = require('mssql');

dotenv.config();

const app = express();
const PORT = process.env.PORT || 3000;

app.set('view engine', 'ejs');
app.set('views', path.join(__dirname, 'views'));
app.use(express.static(path.join(__dirname, 'public')));
app.use(express.urlencoded({ extended: true }));
app.use(express.json());

const config = {
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  server: process.env.DB_HOST,
  database: process.env.DB_NAME,
  port: parseInt(process.env.DB_PORT || '1433'),
  options: {
    encrypt: true,
    trustServerCertificate: false
  }
};
const poolPromise = sql.connect(config);

app.get('/', (req, res) => {
  res.render('index', {
    patientId: '',
    error: null,
    patient: null
  });
});

// app.get('/search_patient', (req, res) => {
//   res.render('search_patient', {
//     patientId: '',
//     error: null,
//     patient: null
//   });
// });

app.post('/patient-search', async (req, res) => {
  try {
    const patientId = (req.body.patientId || '').trim();

    if (!patientId) {
      return res.render('index', {
        patientId: '',
        error: 'Patient ID is required',
        patient: null
      });
    }

    const pool = await poolPromise;
    const result = await pool.request()
      .input('patientId', sql.VarChar, patientId)
      .query(`
        SELECT TOP 1
          patient_account_id AS PatientId,
          patient_name AS PatientName
        FROM PatientMaster
        WHERE patient_account_id = @patientId
      `);

    if (result.recordset.length === 0) {
      return res.render('index', {
        patientId,
        patient: null,
        summary: null,
        error: 'No match found',
      });
    }

    const patient = result.recordset[0];
    const summaryResult = await pool.request()
     .input('patient_account_id', sql.VarChar, patientId)
     .execute('sp_GetPatientSummaryByAccount');

     const summary = summaryResult.recordset[0] || null;

    return res.render('index', {
      patientId,
      patient,
      summary,
      error: null
    });
  } catch (err) {
    console.error('Patient search error:', err);
    return res.status(500).render('index', {
      patientId: req.body.patientId || '',
      error: 'Server error while searching patient',
      patient: null
    });
  }
});

app.get('/patient-encounters', async (req, res) => {
  const patientId = req.query.patient_id;

  try {
    const pool = await poolPromise;
    const result = await pool.request()
      .input('patient_id', sql.VarChar, patientId)
      .execute('sp_GetPatientEncounterGrid');

    res.json(result.recordset);
  } catch (err) {
    console.error('Error fetching encounter grid:', err);
    res.status(500).json([]);
  }
});

app.get('/encounter-line-items', async (req, res) => {
  const encounterNumber = req.query.encounter_number;

  try {
    const pool = await poolPromise;
    const result = await pool.request()
      .input('encounter_number', sql.VarChar, encounterNumber)
      .execute('sp_GetEncounterServiceItems');

    res.json(result.recordset);
  } catch (err) {
    console.error('Error fetching line items:', err);
    res.status(500).json([]);
  }
});

app.listen(PORT, () => {
  console.log(`Server running on http://localhost:${PORT}`);
});
