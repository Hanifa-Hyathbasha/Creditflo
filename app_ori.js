const express = require('express');
const path = require('path');
const bodyParser = require('body-parser');
const dotenv = require('dotenv');
const sql = require('mssql');
const PORT = process.env.PORT || 3001;

dotenv.config();

const app = express();
app.set('view engine', 'ejs');
app.set('views', path.join(__dirname, 'views'));
app.use(express.static(path.join(__dirname, 'public')));
app.use(bodyParser.urlencoded({ extended: true }));
app.use(bodyParser.json());

/* ======================
   DB CONFIG
====================== */
const config = {
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  server: process.env.DB_HOST,
  database: process.env.DB_NAME,
  options: {
    encrypt: false,
    trustServerCertificate: true
  }
};

// Set view engine
app.set('view engine', 'ejs');
app.set('views', path.join(__dirname, 'views'));

// Static files
app.use(express.static(path.join(__dirname, 'public')));


 
// Routes
app.get('/', (req, res) => {
  res.render('index', {
    patientId: '',
    error: null,
    patient: null
  });
});
/* =====================================================
   📋 ENCOUNTER GRID (PATIENT LEVEL)
   Stored Procedure:
   sp_GetPatientEncounterGrid(@patient_id)
===================================================== */
let poolPromise = sql.connect(config);

app.get('/patient-search', (req, res) => {
  res.render('patient-search', { error: null, patient: null });
});

app.post('/patient-search', async (req, res) => {
  try {
    const patientId = req.body.patientId?.trim();

    if (!patientId) {
      return res.render('index', {
        patientId: '',
        error: 'Patient ID is required',
        patient: null
      });
    }

    const result = await pool.request()
      .input('patientId', sql.VarChar, patientId)
      .query(`
        SELECT TOP 1
                  patient_account_id,
                  patient_name
                  FROM PatientMaster
                  WHERE patient_account_id = @patientId
                  OR patient_name LIKE '%' + @searchText + '%'
      `);

    if (result.recordset.length === 0) {
      return res.render('index', {
        patientId,
        error: 'No match found',
        patient: null
      });
    }

    const patient = result.recordset[0];

    return res.render('index', {
      patientId,
      error: null,
      patient
    });

  } catch (err) {
    console.error(err);
    return res.render('index', {
      patientId: req.body.patientId || '',
      error: 'Server error',
      patient: null
    });
  }
});

app.listen(PORT, () => {
  console.log(`Server running on http://localhost:${PORT}`);
});
/* =====================================================
   📋 ENCOUNTER GRID (PATIENT LEVEL)
   Stored Procedure:
   sp_GetPatientEncounterGrid(@patient_id)
===================================================== */
app.get('/patient-encounters', async (req, res) => {
  const patientId = req.query.patient_id;

  try {
    await sql.connect(config);

    const result = await sql.query`
      EXEC sp_GetPatientEncounterGrid @patient_id = ${patientId}
    `;

    res.json(result.recordset);
  } catch (err) {
    console.error('Error fetching encounter grid:', err);
    res.status(500).json([]);
  }
});

/* =====================================================
   ➕ ENCOUNTER LINE ITEMS (EXPAND)
   Stored Procedure:
   sp_GetEncounterServiceItems(@encounter_number)
===================================================== */
app.get('/encounter-line-items', async (req, res) => {
  const encounterNumber = req.query.encounter_number;

  try {
    await sql.connect(config);

    const result = await sql.query`
      EXEC sp_GetEncounterServiceItems @encounter_number = ${encounterNumber}
    `;

    res.json(result.recordset);
  } catch (err) {
    console.error('Error fetching line items:', err);
    res.status(500).json([]);
  }
});


 

app.listen(PORT, () => {
  console.log(`Server running on http://localhost:${PORT}`);
});